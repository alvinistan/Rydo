package app.marketplace.support;

import app.marketplace.bookings.Bookings;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.refunds.Complaints;
import app.marketplace.support.HelpDto.Case;
import app.marketplace.support.HelpDto.CaseRow;
import app.marketplace.support.HelpDto.CompanyCase;
import app.marketplace.support.HelpDto.Complaint;
import app.marketplace.support.HelpDto.Input;
import app.marketplace.support.HelpDto.Message;
import app.marketplace.support.HelpDto.Note;
import app.marketplace.support.HelpDto.Reader;
import app.marketplace.support.HelpDto.Side;
import app.marketplace.support.HelpDto.Status;
import app.marketplace.support.HelpDto.Ticket;
import app.marketplace.support.HelpDto.Topic;
import app.marketplace.support.HelpDto.VanPlace;
import app.marketplace.tracking.LastPlaces;
import app.marketplace.trips.TripSales;
import app.marketplace.users.Account;
import app.marketplace.users.Accounts;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Collection;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** People ask for help, and the team answers. An emergency comes first in the list of the team. */
@Service
@Transactional
public class Help {

    private static final Set<Topic> OF_PASSENGERS = EnumSet.of(Topic.BOOKING, Topic.PAYMENT, Topic.DRIVER_OR_VAN, Topic.LOST_ITEM, Topic.OTHER);
    private static final Set<Topic> OF_DRIVERS = EnumSet.of(Topic.BREAKDOWN, Topic.LATE, Topic.ROAD_CLOSED, Topic.CANNOT_DRIVE, Topic.OTHER);
    private static final int MOST_OPEN = 10;
    private static final int MOST_SHOWN = 200;
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    private record Row(
            UUID id, String reference, UUID openedBy, Side side, Topic topic, UUID bookingId, UUID tripId, Status status, UUID refundId, Complaints.Payer refundPayer,
            Instant createdAt, Instant updatedAt) {}

    private record Said(UUID ticketId, UUID authorId, boolean staff, boolean internal, boolean company, String body, Instant createdAt) {

        /** Neither notes of the team nor what the company answered. */
        boolean forPerson() {
            return !internal && (staff || !company);
        }
    }

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final Owners owners;
    private final TripSales trips;
    private final Bookings bookings;
    private final LastPlaces lastPlaces;
    private final Complaints complaints;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final SecureRandom random = new SecureRandom();

    Help(
            JdbcClient jdbc, Accounts accounts, Owners owners, TripSales trips, Bookings bookings, LastPlaces lastPlaces, Complaints complaints,
            AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.owners = owners;
        this.trips = trips;
        this.bookings = bookings;
        this.lastPlaces = lastPlaces;
        this.complaints = complaints;
        this.audit = audit;
        this.events = events;
    }

    // ---- the person who needs help

    Ticket ask(Input input) {
        var side = input.tripId() == null ? Side.PASSENGER : Side.DRIVER;
        if (!(side == Side.DRIVER ? OF_DRIVERS : OF_PASSENGERS).contains(input.topic())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "TOPIC_NOT_POSSIBLE", "This topic does not fit here.");
        }
        var text = input.text() == null || input.text().isBlank() ? null : input.text().strip();
        if (text == null && (side == Side.PASSENGER || input.topic() == Topic.OTHER)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "MESSAGE_NEEDED", "Write what happened.");
        }
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(CurrentUser.id()).query(Integer.class).optional();
        var open = jdbc.sql("SELECT count(*) FROM support_tickets WHERE opened_by = ? AND status = 'OPEN' AND topic <> 'EMERGENCY'")
                .param(CurrentUser.id()).query(Integer.class).single();
        if (open >= MOST_OPEN) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_OPEN", "Please wait until we have answered your other messages.");
        }
        var id = save(side, input.topic(), input.bookingId(), input.tripId());
        if (text != null) {
            say(id, false, false, text);
        }
        tellCompany(input.topic(), input.tripId(), text);
        return own(id);
    }

    /** Never refuses for a reason that can wait. Pressed again, it is the same emergency. */
    Ticket emergency(UUID bookingId, UUID tripId) {
        // Two taps at the same moment wait for each other.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(CurrentUser.id()).query(Integer.class).optional();
        var open = jdbc.sql("SELECT id FROM support_tickets WHERE opened_by = ? AND topic = 'EMERGENCY' AND status <> 'CLOSED'")
                .param(CurrentUser.id()).query(UUID.class).optional();
        if (open.isPresent()) {
            jdbc.sql("UPDATE support_tickets SET status = 'OPEN', updated_at = now() WHERE id = ?").param(open.get()).update();
            return own(open.get());
        }
        var id = save(tripId == null ? Side.PASSENGER : Side.DRIVER, Topic.EMERGENCY, bookingId, tripId);
        tellCompany(Topic.EMERGENCY, tripId, null);
        return own(id);
    }

    @Transactional(readOnly = true)
    List<Ticket> mine(Side side) {
        return tickets(jdbc.sql("SELECT * FROM support_tickets WHERE opened_by = ? AND side = ? ORDER BY created_at DESC LIMIT ?")
                .params(CurrentUser.id(), side.name(), MOST_SHOWN).query(Row.class).list());
    }

    @Transactional(readOnly = true)
    Ticket own(UUID id) {
        return tickets(List.of(mustOwn(id, ""))).getFirst();
    }

    Ticket write(UUID id, String text) {
        requireOpen(mustOwn(id, " FOR UPDATE"));
        say(id, false, false, text.strip());
        move(id, Status.OPEN);
        return own(id);
    }

    private Row mustOwn(UUID id, String lock) {
        return find(id, lock).filter(row -> row.openedBy().equals(CurrentUser.id())).orElseThrow(Help::notFound);
    }

    private UUID save(Side side, Topic topic, UUID bookingId, UUID tripId) {
        if (side == Side.DRIVER && (bookingId != null || !trips.drives(tripId, CurrentUser.id()))) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        var trip = tripId;
        if (bookingId != null) {
            trip = bookings.tripOfOwn(bookingId);
        }
        return jdbc.sql("INSERT INTO support_tickets (reference, opened_by, side, topic, booking_id, trip_id) VALUES (:reference, :user, :side, :topic, :booking, :trip) RETURNING id")
                .param("reference", reference()).param("user", CurrentUser.id()).param("side", side.name()).param("topic", topic.name())
                .param("booking", bookingId, java.sql.Types.OTHER).param("trip", trip, java.sql.Types.OTHER).query(UUID.class).single();
    }

    /** Only what a driver reports. What a passenger writes may be about the company, so only the team reads it. */
    private void tellCompany(Topic topic, UUID tripId, String text) {
        if (tripId != null) {
            events.publishEvent(new DriverNeedsHelp(DriverNeedsHelp.Topic.valueOf(topic.name()), trips.summaries(List.of(tripId)).get(tripId), text));
        }
    }

    // ---- the team

    @Transactional(readOnly = true)
    List<CaseRow> list(Collection<Status> statuses) {
        var rows = jdbc.sql("""
                SELECT * FROM support_tickets WHERE status IN (:statuses)
                ORDER BY status = 'CLOSED', topic <> 'EMERGENCY', CASE WHEN status = 'CLOSED' THEN NULL ELSE updated_at END, updated_at DESC LIMIT :most
                """).param("statuses", statuses.stream().map(Enum::name).toList()).param("most", MOST_SHOWN).query(Row.class).list();
        var said = messages(rows);
        var names = accounts.names(rows.stream().map(Row::openedBy).collect(Collectors.toSet()));
        return rows.stream().map(row -> new CaseRow(
                row.id(), row.reference(), row.side(), row.topic(), row.status(), row.createdAt(), row.updatedAt(), names.get(row.openedBy()),
                said.getOrDefault(row.id(), List.of()).stream().filter(Said::forPerson).reduce((a, b) -> b).map(Said::body).orElse(null))).toList();
    }

    @Transactional(readOnly = true)
    Case one(UUID id) {
        var row = find(id, "").orElseThrow(Help::notFound);
        var said = messages(List.of(row)).getOrDefault(id, List.of());
        var names = accounts.names(said.stream().map(Said::authorId).collect(Collectors.toSet()));
        var person = accounts.find(row.openedBy()).orElseThrow();
        var trip = row.tripId() == null ? null : trips.summaries(List.of(row.tripId())).get(row.tripId());
        return new Case(
                id, row.reference(), row.side(), row.topic(), row.status(), row.createdAt(), person.fullName(), person.phone(),
                row.bookingId() == null ? null : bookings.referenceOf(row.bookingId()), trip == null ? null : new HelpDto.Trip(
                        trip.id(), trip.status(), trip.from(), trip.to(), trip.departsAt(), trip.company(),
                        owners.find(trip.ownerId()).flatMap(owner -> accounts.find(owner.userId())).map(Account::phone).orElse(null), trip.vehicle(),
                        trip.registrationNumber(), trip.driver()), complaint(row),
                said.stream().map(one -> new Note(names.getOrDefault(one.authorId(), ""), one.staff(), one.internal(), one.company(), one.body(), one.createdAt())).toList());
    }

    private Complaint complaint(Row row) {
        if (row.bookingId() == null) {
            return null;
        }
        var possible = complaints.possible(row.bookingId());
        return new Complaint(
                possible.state(), possible.paid(), possible.back(), possible.left(), row.refundId() == null ? null : complaints.amount(row.refundId()),
                row.refundPayer());
    }

    Case answer(UUID id, String text, Reader to) {
        var row = find(id, " FOR UPDATE").orElseThrow(Help::notFound);
        requireOpen(row);
        var both = to == Reader.BOTH;
        if (both && row.bookingId() == null) {
            throw new ApiException(HttpStatus.CONFLICT, "NO_COMPANY_TO_ASK", "This conversation is not about a booking.");
        }
        say(id, true, to == Reader.TEAM, both, text.strip());
        if (both) {
            var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
            events.publishEvent(new CompanyAsked(id, bookings.referenceOf(row.bookingId()), trip.ownerId(), text.strip()));
        }
        if (to != Reader.TEAM) {
            move(id, Status.ANSWERED);
            events.publishEvent(new HelpAnswered(id, row.reference(), row.openedBy(), row.side() == Side.DRIVER, text.strip()));
        }
        return one(id);
    }

    /** @param note what was done, for the team */
    Case close(UUID id, String note) {
        var row = find(id, " FOR UPDATE").orElseThrow(Help::notFound);
        requireOpen(row);
        say(id, true, true, note.strip());
        move(id, Status.CLOSED);
        record("CLOSE", row, Map.of("status", Status.CLOSED.name()));
        return one(id);
    }

    /** Sends money back after a complaint and closes it. */
    Case refund(UUID id, BigDecimal amount, Complaints.Payer payer) {
        var row = find(id, " FOR UPDATE").orElseThrow(Help::notFound);
        requireOpen(row);
        if (row.bookingId() == null) {
            throw new ApiException(HttpStatus.CONFLICT, "NO_COMPANY_TO_ASK", "This conversation is not about a booking.");
        }
        var refund = complaints.refund(row.bookingId(), amount, payer);
        jdbc.sql("UPDATE support_tickets SET status = 'CLOSED', refund_id = ?, refund_payer = ?, updated_at = now() WHERE id = ?").params(refund, payer.name(), id).update();
        record("COMPLAINT_REFUND", row, Map.of("status", Status.CLOSED.name(), "amount", amount, "payer", payer.name()));
        return one(id);
    }

    // ---- the company of the trip

    @Transactional(readOnly = true)
    CompanyCase companyCase(UUID id) {
        var row = mustBeAsked(id, "");
        var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
        return new CompanyCase(
                id, row.reference(), row.status(), bookings.referenceOf(row.bookingId()), trip.id(), trip.from(), trip.to(), trip.departsAt(), trip.registrationNumber(),
                messages(List.of(row)).get(id).stream().filter(Said::company).map(one -> new Message(one.staff(), one.body(), one.createdAt())).toList());
    }

    CompanyCase companyAnswers(UUID id, String text) {
        requireOpen(mustBeAsked(id, " FOR UPDATE"));
        say(id, false, false, true, text.strip());
        move(id, Status.OPEN);
        return companyCase(id);
    }

    /** Only once the team wrote to the company. Until then it does not know of the complaint. */
    private Row mustBeAsked(UUID id, String lock) {
        var company = owners.current().id();
        return find(id, lock).filter(row -> row.bookingId() != null && trips.summaries(List.of(row.tripId())).get(row.tripId()).ownerId().equals(company))
                .filter(row -> jdbc.sql("SELECT EXISTS (SELECT 1 FROM support_messages WHERE ticket_id = ? AND company)").param(id).query(Boolean.class).single())
                .orElseThrow(Help::notFound);
    }

    // ---- emergencies

    /** Only in an emergency, because a driver is not to be watched without a reason. */
    VanPlace vanPlace(UUID id) {
        var row = find(id, "").orElseThrow(Help::notFound);
        if (row.topic() != Topic.EMERGENCY || row.status() == Status.CLOSED || row.tripId() == null) {
            throw new ApiException(HttpStatus.CONFLICT, "PLACE_NOT_SHOWN", "The place of a van is shown only in an open emergency.");
        }
        record("SEE_PLACE", row, Map.of("trip", row.tripId()));
        return lastPlaces.of(row.tripId()).map(place -> new VanPlace(place.latitude(), place.longitude(), place.at())).orElseGet(() -> new VanPlace(null, null, null));
    }

    @Transactional(readOnly = true)
    public Waiting emergencies() {
        return waiting("topic = 'EMERGENCY' AND status <> 'CLOSED'");
    }

    @Transactional(readOnly = true)
    public Waiting unanswered() {
        return waiting("topic <> 'EMERGENCY' AND status = 'OPEN'");
    }

    private Waiting waiting(String which) {
        return jdbc.sql("SELECT count(*) AS count, min(updated_at) AS oldest FROM support_tickets WHERE " + which).query(Waiting.class).single();
    }

    // ---- both

    private java.util.Optional<Row> find(UUID id, String lock) {
        return jdbc.sql("SELECT * FROM support_tickets WHERE id = ?" + lock).param(id).query(Row.class).optional();
    }

    private void say(UUID id, boolean staff, boolean internal, String text) {
        say(id, staff, internal, false, text);
    }

    private void say(UUID id, boolean staff, boolean internal, boolean company, String text) {
        // The time of the clock, so that two messages of one transaction keep their order.
        jdbc.sql("INSERT INTO support_messages (ticket_id, author_id, staff, internal, company, body, created_at) VALUES (?, ?, ?, ?, ?, ?, clock_timestamp())")
                .params(id, CurrentUser.id(), staff, internal, company, text).update();
    }

    private void move(UUID id, Status status) {
        jdbc.sql("UPDATE support_tickets SET status = ?, updated_at = now() WHERE id = ?").params(status.name(), id).update();
    }

    private void record(String action, Row row, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "HELP", row.id(), Map.of("status", row.status().name()), after));
    }

    private Map<UUID, List<Said>> messages(Collection<Row> rows) {
        return rows.isEmpty() ? Map.of() : jdbc.sql("SELECT ticket_id, author_id, staff, internal, company, body, created_at FROM support_messages WHERE ticket_id IN (:ids) ORDER BY created_at")
                .param("ids", rows.stream().map(Row::id).toList()).query(Said.class).list().stream().collect(Collectors.groupingBy(Said::ticketId));
    }

    /** What the person sees: no notes of the team, and no names of the staff. */
    private List<Ticket> tickets(List<Row> rows) {
        var said = messages(rows);
        return rows.stream().map(row -> new Ticket(
                row.id(), row.reference(), row.side(), row.topic(), row.status(), row.bookingId(), row.tripId(), row.createdAt(),
                said.getOrDefault(row.id(), List.of()).stream().filter(Said::forPerson).map(one -> new Message(one.staff(), one.body(), one.createdAt())).toList()))
                .toList();
    }

    private static void requireOpen(Row row) {
        if (row.status() == Status.CLOSED) {
            throw new ApiException(HttpStatus.CONFLICT, "HELP_CLOSED", "This conversation is closed. Please write a new message.");
        }
    }

    private String reference() {
        return "HP-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "HELP_NOT_FOUND", "There is no such message.");
    }
}
