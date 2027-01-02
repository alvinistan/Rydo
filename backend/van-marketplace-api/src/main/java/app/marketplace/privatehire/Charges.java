package app.marketplace.privatehire;

import app.marketplace.bookings.Bookings;
import app.marketplace.bookings.Bookings.HiredVan;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.privatehire.ChargeDto.DriverInput;
import app.marketplace.privatehire.ChargeDto.Input;
import app.marketplace.privatehire.ChargeDto.Limit;
import app.marketplace.privatehire.ChargeDto.Settings;
import app.marketplace.privatehire.ChargeDto.Status;
import app.marketplace.privatehire.ChargeDto.Type;
import app.marketplace.privatehire.ChargeDto.View;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Extra charges of a hired van. The fare of the booking never changes, and nothing is payable before the passenger approves it. */
@Service
@Transactional
public class Charges {

    private static final int MOST_WAITING = 5;
    private static final Duration AFTER_ARRIVAL = Duration.ofDays(1);

    private record Row(
            UUID id, UUID bookingId, Type chargeType, String description, BigDecimal amount, Status status, UUID requestedBy, Instant createdAt, Instant decidedAt) {

        View view() {
            return new View(id, bookingId, chargeType, description, amount, status, createdAt, decidedAt);
        }
    }

    private static final String SELECT = "SELECT id, booking_id, charge_type, description, amount, status, requested_by, created_at, decided_at FROM additional_charges ";

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final Owners owners;
    private final TripSales trips;
    private final BusinessRules rules;
    private final StatusHistory history;
    private final ApplicationEventPublisher events;

    Charges(JdbcClient jdbc, Bookings bookings, Owners owners, TripSales trips, BusinessRules rules, StatusHistory history, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.owners = owners;
        this.trips = trips;
        this.rules = rules;
        this.history = history;
        this.events = events;
    }

    // ---- what the admin allows

    @Transactional(readOnly = true)
    Settings settings(UUID tripId) {
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        if (trip == null || !trips.drives(tripId, CurrentUser.id()) && !owners.find(trip.ownerId()).filter(owner -> owner.userId().equals(CurrentUser.id())).isPresent()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        return allowed(trip.ownerId());
    }

    private Settings allowed(UUID ownerId) {
        var value = rules.current("EXTRA_CHARGES", ownerId, "PRIVATE_HIRE").value();
        if (!(Boolean) value.get("enabled")) {
            return new Settings(false, List.of());
        }
        var limits = (Map<?, ?>) value.get("limits");
        return new Settings(true, Arrays.stream(Type.values()).filter(type -> limits.containsKey(type.name()))
                .map(type -> new Limit(type, new BigDecimal(limits.get(type.name()).toString()))).toList());
    }

    // ---- the company

    View ask(Input in) {
        var owner = owners.currentForChange();
        var van = bookings.hiredVan(in.tripId()).filter(hired -> hired.trip().ownerId().equals(owner.id()))
                .orElseThrow(Charges::noHire);
        if (Instant.now().isAfter(van.trip().arrivesAt().plus(AFTER_ARRIVAL))) {
            throw conflict("TOO_LATE_FOR_CHARGE", "Extra charges can be sent until one day after the arrival.");
        }
        return send(van, in.type(), in.note(), in.amount());
    }

    private View send(HiredVan van, Type type, String note, BigDecimal amount) {
        var allowed = allowed(van.trip().ownerId());
        if (!allowed.enabled()) {
            throw conflict("EXTRA_CHARGES_OFF", "Extra charges are switched off.");
        }
        var limit = allowed.kinds().stream().filter(kind -> kind.type() == type).findFirst()
                .orElseThrow(() -> conflict("CHARGE_KIND_OFF", "This kind of extra charge is not allowed."));
        if (amount.compareTo(limit.maximum()) > 0) {
            throw conflict("CHARGE_TOO_HIGH", "This is more than the most that is allowed for this kind of extra charge.");
        }
        // One after the other, so that the limit holds.
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR UPDATE").param(van.trip().ownerId()).query(Integer.class).single();
        if (jdbc.sql("SELECT count(*) FROM additional_charges WHERE booking_id = ? AND status = 'PENDING_APPROVAL'").param(van.bookingId())
                .query(Integer.class).single() >= MOST_WAITING) {
            throw conflict("TOO_MANY_CHARGES_OPEN", "Wait until the customer has answered the other charges.");
        }
        var id = jdbc.sql("""
                INSERT INTO additional_charges (booking_id, charge_type, description, amount, requested_by) VALUES (?, ?, ?, ?, ?) RETURNING id
                """).params(van.bookingId(), type.name(), note.strip(), amount, CurrentUser.id()).query(UUID.class).single();
        history.record(StatusHistory.Kind.CHARGE, id, null, Status.PENDING_APPROVAL.name(), CurrentUser.id(), null);
        events.publishEvent(new ChargeAsked(van.passengerUserId(), van.bookingId(), van.reference(), van.trip().company(), amount));
        return find(id, "").view();
    }

    @Transactional(readOnly = true)
    List<View> ofTrip(UUID tripId) {
        var owner = owners.current();
        return bookings.hiredVan(tripId).filter(van -> van.trip().ownerId().equals(owner.id())).map(HiredVan::bookingId).map(this::list)
                .orElse(List.of());
    }

    View withdraw(UUID id) {
        var owner = owners.currentForChange();
        var row = find(id, "FOR UPDATE");
        bookings.hiredVanOf(row.bookingId()).filter(van -> van.trip().ownerId().equals(owner.id())).orElseThrow(Charges::notFound);
        if (row.status() == Status.WITHDRAWN) {
            return row.view();
        }
        if (row.status() != Status.PENDING_APPROVAL && row.status() != Status.APPROVED) {
            throw conflict("CHARGE_DECIDED", "This charge was already paid or refused.");
        }
        set(row, Status.WITHDRAWN, CurrentUser.id());
        return find(id, "").view();
    }

    // ---- the driver

    /** Where the waiting and the extra stops happen, so only during the trip. Before and after it the company asks. */
    View askAsDriver(UUID tripId, DriverInput in) {
        var van = driven(tripId).orElseThrow(Charges::noHire);
        if (!trips.onTheRoad(tripId)) {
            throw conflict("TRIP_STATUS_WRONG", "The driver can ask for an extra charge only during the trip.");
        }
        return send(van, in.type(), in.note(), in.amount());
    }

    @Transactional(readOnly = true)
    List<View> ofDriver(UUID tripId) {
        return driven(tripId).map(HiredVan::bookingId).map(this::list).orElse(List.of());
    }

    private Optional<HiredVan> driven(UUID tripId) {
        if (!trips.drives(tripId, CurrentUser.id())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        return bookings.hiredVan(tripId);
    }

    // ---- the passenger

    @Transactional(readOnly = true)
    List<View> ofBooking(UUID bookingId) {
        if (!bookings.isOwn(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
        return list(bookingId);
    }

    View decide(UUID id, boolean agreed) {
        var row = own(id);
        var to = agreed ? Status.APPROVED : Status.REJECTED;
        if (row.status() == to || agreed && row.status() == Status.PAID) {
            return row.view();
        }
        if (row.status() != Status.PENDING_APPROVAL) {
            throw conflict("CHARGE_DECIDED", "This charge was already decided or taken back.");
        }
        jdbc.sql("UPDATE additional_charges SET status = ?, decided_by = ?, decided_at = now() WHERE id = ?").params(to.name(), CurrentUser.id(), id).update();
        history.record(StatusHistory.Kind.CHARGE, id, row.status().name(), to.name(), CurrentUser.id(), null);
        bookings.hiredVanOf(row.bookingId()).ifPresent(van -> {
            // An owner who drives hears it once.
            var byCompany = owners.find(van.trip().ownerId()).filter(owner -> owner.userId().equals(row.requestedBy())).isPresent();
            var driver = !byCompany && trips.drives(van.trip().id(), row.requestedBy()) ? row.requestedBy() : null;
            events.publishEvent(new ChargeAnswered(van.trip().ownerId(), driver, van.trip().id(), van.reference(), row.amount(), agreed));
        });
        return find(id, "").view();
    }

    // ---- for payments

    /** What the person who is logged in has to pay for a charge that this person approved. */
    public BigDecimal due(UUID bookingId, UUID id) {
        var row = own(id);
        if (!row.bookingId().equals(bookingId)) {
            throw notFound();
        }
        if (row.status() != Status.APPROVED) {
            throw conflict("CHARGE_NOT_PAYABLE", "Only a charge that you have approved can be paid, and only once.");
        }
        return row.amount();
    }

    /** The money for this charge has arrived. */
    public Bookings.Confirmation confirm(UUID id) {
        var row = find(id, "FOR UPDATE");
        return switch (row.status()) {
            case APPROVED -> {
                set(row, Status.PAID, null);
                yield Bookings.Confirmation.CONFIRMED;
            }
            case PAID -> Bookings.Confirmation.ALREADY_CONFIRMED;
            default -> Bookings.Confirmation.NOT_POSSIBLE;
        };
    }

    // ---- reading and writing

    private void set(Row row, Status to, UUID actor) {
        jdbc.sql("UPDATE additional_charges SET status = ? WHERE id = ?").params(to.name(), row.id()).update();
        history.record(StatusHistory.Kind.CHARGE, row.id(), row.status().name(), to.name(), actor, null);
    }

    private List<View> list(UUID bookingId) {
        return jdbc.sql(SELECT + "WHERE booking_id = ? ORDER BY created_at DESC").param(bookingId).query(Row.class).list().stream()
                .map(Row::view).toList();
    }

    private Row find(UUID id, String lock) {
        return jdbc.sql(SELECT + "WHERE id = ? " + lock).param(id).query(Row.class).optional().orElseThrow(Charges::notFound);
    }

    private Row own(UUID id) {
        var row = find(id, "FOR UPDATE");
        if (!bookings.isOwn(row.bookingId())) {
            throw notFound();
        }
        return row;
    }

    private static ApiException noHire() {
        return new ApiException(HttpStatus.NOT_FOUND, "NO_HIRE", "Nobody has hired the full van of this trip.");
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "CHARGE_NOT_FOUND", "There is no such charge.");
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
