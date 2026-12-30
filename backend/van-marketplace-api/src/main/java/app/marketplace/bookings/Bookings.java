package app.marketplace.bookings;

import app.marketplace.bookings.BookingDto.PassengerInput;
import app.marketplace.bookings.BookingDto.PassengerView;
import app.marketplace.bookings.BookingDto.SeatInput;
import app.marketplace.bookings.BookingDto.Status;
import app.marketplace.bookings.BookingDto.StopView;
import app.marketplace.bookings.BookingDto.TripPassenger;
import app.marketplace.bookings.BookingDto.View;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.inventory.Seats;
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Bookings of single seats. A booking first only holds its seats. It is confirmed by a payment, and the database gives
 * each seat to one booking at most.
 */
@Service
@Transactional
public class Bookings {

    /** The text of the notice that the van may change. A new text gets a new version. */
    static final String TRANSFER_NOTICE = "2026-12";

    private static final int MOST_UNPAID = 3;
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    /** What has to be paid, and until when the seats are kept. */
    public record Due(UUID bookingId, BigDecimal amount, Instant until) {}

    public enum Confirmation { CONFIRMED, ALREADY_CONFIRMED, NOT_POSSIBLE }

    private record Row(
            UUID id, String reference, UUID tripId, UUID passengerId, UUID pickupStopId, UUID dropoffStopId, BigDecimal fareAmount,
            UUID cancellationRuleId, Status status, Instant createdAt, Instant heldUntil) {}

    private record Person(UUID bookingId, UUID id, String fullName, String phone, int seatNo, String label, BigDecimal seatFare) {}

    private static final String SELECT = """
            SELECT b.id, b.reference, b.trip_id, b.passenger_id, b.pickup_stop_id, b.dropoff_stop_id, b.fare_amount, b.cancellation_rule_id, b.status,
                   b.created_at, (SELECT max(h.expires_at) FROM seat_holds h WHERE h.booking_id = b.id AND h.status = 'ACTIVE') AS held_until
            FROM bookings b\s""";

    private final JdbcClient jdbc;
    private final TripSales trips;
    private final Seats seats;
    private final Pricing pricing;
    private final Owners owners;
    private final StatusHistory history;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;
    private final Duration holdTime;
    private final SecureRandom random = new SecureRandom();

    Bookings(
            JdbcClient jdbc, TripSales trips, Seats seats, Pricing pricing, Owners owners, StatusHistory history, ApplicationEventPublisher events,
            PlatformTransactionManager transactions, @Value("${marketplace.bookings.hold-minutes}") int holdMinutes) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.seats = seats;
        this.pricing = pricing;
        this.owners = owners;
        this.history = history;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
        this.holdTime = Duration.ofMinutes(holdMinutes);
    }

    /** @param key chosen by the app, so that a request that is sent twice makes one booking */
    View bookSeats(SeatInput in, String key) {
        var user = CurrentUser.id();
        var earlier = repeated(user, key, in);
        if (earlier != null) {
            return get(earlier);
        }
        // One user after the other, so that the limit holds for requests at the same moment.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR UPDATE").param(user).query(Integer.class).single();
        var unpaid = jdbc.sql("SELECT count(*) FROM seat_holds WHERE user_id = ? AND status = 'ACTIVE' AND expires_at > now()").param(user).query(Integer.class).single();
        if (unpaid >= MOST_UNPAID) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_UNPAID", "Pay or cancel your other bookings first.");
        }
        var sale = trips.seats(in.tripId());
        checkStops(sale, in);
        var seatNos = in.passengers().stream().map(PassengerInput::seatNo).collect(Collectors.toSet());
        if (seatNos.size() != in.passengers().size()) {
            throw invalid("SEATS_WRONG", "Each passenger needs a different seat.");
        }
        var plan = seats.ofTrip(in.tripId()).stream().collect(Collectors.toMap(Seats.Seat::seatNo, seat -> seat));
        for (var passenger : in.passengers()) {
            var seat = plan.get(passenger.seatNo());
            if (seat == null) {
                throw invalid("SEATS_WRONG", "There is no such seat.");
            }
            if (seat.ladies() && !passenger.woman()) {
                throw invalid("LADIES_SEAT", "Seat " + seat.label() + " is kept for women.");
            }
        }
        var fare = sale.seatPrice().multiply(BigDecimal.valueOf(seatNos.size()));
        var id = jdbc.sql("""
                INSERT INTO bookings (reference, trip_id, original_trip_id, passenger_id, booking_type, payment_method, pickup_stop_id, dropoff_stop_id,
                  fare_amount, fare_breakdown, commission_rule_id, cancellation_rule_id)
                VALUES (:reference, :trip, :trip, :user, 'SEAT', 'ONLINE', :pickup, :dropoff, :fare,
                  jsonb_build_object('seats', :count::int, 'seatPrice', :price::numeric), :commission, :cancellation) RETURNING id
                """).param("reference", reference()).param("trip", in.tripId()).param("user", user).param("pickup", in.pickupStopId())
                .param("dropoff", in.dropoffStopId()).param("fare", fare).param("count", seatNos.size()).param("price", sale.seatPrice())
                .param("commission", pricing.commission(sale.ownerId(), sale.product()).ruleId())
                .param("cancellation", pricing.cancellation(sale.ownerId(), sale.product()).ruleId())
                .query(UUID.class).single();
        var until = Instant.now().plus(holdTime);
        seats.hold(in.tripId(), user, id, seatNos, until.isBefore(sale.departsAt()) ? until : sale.departsAt());
        for (var passenger : in.passengers()) {
            var person = jdbc.sql("INSERT INTO booking_passengers (booking_id, full_name, phone, gender) VALUES (?, ?, ?, ?) RETURNING id")
                    .params(id, passenger.fullName().strip(), passenger.phone(), passenger.woman() ? "FEMALE" : "UNDISCLOSED").query(UUID.class).single();
            jdbc.sql("INSERT INTO booking_seats (booking_id, trip_id, seat_no, passenger_id, seat_fare) VALUES (?, ?, ?, ?, ?)")
                    .params(id, in.tripId(), passenger.seatNo(), person, sale.seatPrice()).update();
        }
        history.record(StatusHistory.Kind.BOOKING, id, null, Status.PENDING_PAYMENT.name(), user, null);
        jdbc.sql("UPDATE idempotency_keys SET response_status = 201, response_body = jsonb_build_object('id', ?::text) WHERE user_id = ? AND operation = 'BOOK_SEATS' AND key = ?")
                .params(id.toString(), user, key).update();
        return get(id);
    }

    @Transactional(readOnly = true)
    List<View> list() {
        return views(jdbc.sql(SELECT + "WHERE b.passenger_id = ? ORDER BY b.created_at DESC LIMIT 200").param(CurrentUser.id()).query(Row.class).list());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        return views(List.of(own(id))).getFirst();
    }

    /** Gives up seats that are not paid yet. Paid bookings need a refund, which comes with the finance phase. */
    View cancel(UUID id) {
        var row = lock(own(id).id());
        if (row.status() == Status.CONFIRMED) {
            throw new ApiException(HttpStatus.CONFLICT, "REFUNDS_NOT_READY", "Paid bookings cannot be cancelled here yet. Please contact support.");
        }
        if (row.status() != Status.PENDING_PAYMENT) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        end(row, Status.CANCELLED, CurrentUser.id());
        return get(id);
    }

    /** Who travels on a trip of the company that is logged in. */
    @Transactional(readOnly = true)
    List<TripPassenger> passengers(UUID tripId) {
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        if (trip == null || !trip.ownerId().equals(owners.current().id())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW')").param(tripId).query(Row.class).list();
        var people = people(rows.stream().map(Row::id).toList());
        return rows.stream().flatMap(row -> people.get(row.id()).stream().map(person -> Map.entry(person.seatNo(), new TripPassenger(
                        row.reference(), person.label(), person.fullName(), person.phone(), stop(trip, row.pickupStopId()), stop(trip, row.dropoffStopId()),
                        person.seatFare()))))
                .sorted(Map.Entry.comparingByKey()).map(Map.Entry::getValue).toList();
    }

    // ---- for payments and tickets

    /**
     * What the person who is logged in still has to pay for this booking.
     *
     * @param transferNotice the version of the notice that the van may change, which this person has accepted
     */
    public Due due(UUID bookingId, String transferNotice) {
        var row = lock(own(bookingId).id());
        if (row.status() != Status.PENDING_PAYMENT || row.heldUntil() == null || !row.heldUntil().isAfter(Instant.now())) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_NOT_PAYABLE", "The seats are no longer held for this booking.");
        }
        if (!TRANSFER_NOTICE.equals(transferNotice)) {
            throw invalid("NOTICE_NOT_ACCEPTED", "Please read and accept the notice that your van may change.");
        }
        jdbc.sql("UPDATE bookings SET transfer_notice_version = coalesce(transfer_notice_version, ?) WHERE id = ?").params(TRANSFER_NOTICE, bookingId).update();
        return new Due(row.id(), row.fareAmount(), row.heldUntil());
    }

    /** True if the booking belongs to the person who is logged in. */
    @Transactional(readOnly = true)
    public boolean isOwn(UUID bookingId) {
        return find(bookingId, "").filter(row -> row.passengerId().equals(CurrentUser.id())).isPresent();
    }

    /**
     * The full price has arrived. Also when the money comes after the hold has run out, as long as the seats are free.
     * If not, the money has to go back.
     */
    public Confirmation confirm(UUID bookingId) {
        var tripId = find(bookingId, "").orElseThrow().tripId();
        // The trip first and then the booking, like everywhere else.
        var runs = trips.stillRuns(tripId);
        var row = lock(bookingId);
        if (row.status() == Status.CONFIRMED || row.status() == Status.COMPLETED || row.status() == Status.NO_SHOW) {
            return Confirmation.ALREADY_CONFIRMED;
        }
        var people = people(List.of(bookingId)).get(bookingId);
        if (!runs || row.status() == Status.CANCELLED) {
            return Confirmation.NOT_POSSIBLE;
        }
        if (!seats.sell(tripId, bookingId, people.stream().map(Person::seatNo).collect(Collectors.toSet()))) {
            return Confirmation.NOT_POSSIBLE;
        }
        jdbc.sql("UPDATE bookings SET status = 'CONFIRMED', confirmed_at = now(), updated_at = now() WHERE id = ?").param(bookingId).update();
        history.record(StatusHistory.Kind.BOOKING, bookingId, row.status().name(), Status.CONFIRMED.name(), null, "Paid");
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        events.publishEvent(new BookingConfirmed(
                bookingId, row.reference(), row.passengerId(), trip, stop(trip, row.pickupStopId()).at(),
                people.stream().map(person -> new BookingConfirmed.Traveller(person.id(), person.seatNo(), person.label())).toList()));
        return Confirmation.CONFIRMED;
    }

    /** Ends bookings that nobody paid in time. The seats were free from that moment already. */
    @Scheduled(fixedDelay = 60_000, initialDelay = 60_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void expire() {
        var late = jdbc.sql("""
                SELECT b.id FROM bookings b WHERE b.status = 'PENDING_PAYMENT'
                  AND NOT EXISTS (SELECT 1 FROM seat_holds h WHERE h.booking_id = b.id AND h.status = 'ACTIVE' AND h.expires_at > now()) LIMIT 500
                """).query(UUID.class).list();
        for (var id : late) {
            transaction.executeWithoutResult(state -> {
                var row = lock(id);
                if (row.status() == Status.PENDING_PAYMENT) {
                    end(row, Status.EXPIRED, null);
                }
            });
        }
    }

    private void end(Row row, Status to, UUID actor) {
        seats.letGo(row.id(), to == Status.EXPIRED);
        jdbc.sql("UPDATE bookings SET status = :to, cancelled_at = CASE WHEN :to = 'CANCELLED' THEN now() END, updated_at = now() WHERE id = :id")
                .param("to", to.name()).param("id", row.id()).update();
        history.record(StatusHistory.Kind.BOOKING, row.id(), row.status().name(), to.name(), actor, to == Status.EXPIRED ? "Not paid in time" : null);
    }

    // ---- reading

    private Optional<Row> find(UUID id, String lock) {
        return jdbc.sql(SELECT + "WHERE b.id = ?" + lock).param(id).query(Row.class).optional();
    }

    private Row lock(UUID id) {
        return find(id, " FOR UPDATE OF b").orElseThrow(Bookings::notFound);
    }

    private Row own(UUID id) {
        return find(id, "").filter(row -> row.passengerId().equals(CurrentUser.id())).orElseThrow(Bookings::notFound);
    }

    private Map<UUID, List<Person>> people(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT s.booking_id, p.id, p.full_name, p.phone, s.seat_no::int AS seat_no, t.label, s.seat_fare
                FROM booking_seats s JOIN booking_passengers p ON p.id = s.passenger_id
                JOIN trip_seats t ON t.trip_id = s.trip_id AND t.seat_no = s.seat_no
                WHERE s.booking_id IN (:ids) AND s.released_at IS NULL ORDER BY s.seat_no
                """).param("ids", bookings).query(Person.class).list().stream().collect(Collectors.groupingBy(Person::bookingId));
    }

    private List<View> views(List<Row> rows) {
        var people = people(rows.stream().map(Row::id).toList());
        var found = trips.summaries(rows.stream().map(Row::tripId).collect(Collectors.toSet()));
        return rows.stream().map(row -> {
            var trip = found.get(row.tripId());
            var travellers = people.getOrDefault(row.id(), List.of());
            var sold = row.status() == Status.CONFIRMED || row.status() == Status.COMPLETED || row.status() == Status.NO_SHOW;
            var terms = pricing.cancellation(row.cancellationRuleId());
            return new View(
                    row.id(), row.reference(), row.status(), row.tripId(), trip.product(), trip.company(), trip.vehicle(),
                    sold ? trip.registrationNumber() : null, sold ? trip.driver() : null, trip.from(), trip.to(), trip.departsAt(), trip.arrivesAt(),
                    stop(trip, row.pickupStopId()), stop(trip, row.dropoffStopId()),
                    travellers.stream().map(p -> new PassengerView(p.seatNo(), p.label(), p.fullName(), p.phone())).toList(),
                    travellers.getFirst().seatFare(), row.fareAmount(), row.status() == Status.PENDING_PAYMENT ? row.heldUntil() : null,
                    terms.freeUntilHours(), terms.lateRefundPercent(), row.createdAt());
        }).toList();
    }

    private static StopView stop(TripSales.Summary trip, UUID id) {
        return trip.stops().stream().filter(stop -> stop.id().equals(id)).findFirst().map(stop -> new StopView(stop.place(), stop.at())).orElseThrow();
    }

    // ---- checks

    private static void checkStops(TripSales.Sale sale, SeatInput in) {
        var on = sale.stops().stream().filter(stop -> stop.id().equals(in.pickupStopId()) && stop.pickup()).findFirst();
        var off = sale.stops().stream().filter(stop -> stop.id().equals(in.dropoffStopId()) && !stop.pickup()).findFirst();
        if (on.isEmpty() || off.isEmpty() || on.get().order() >= off.get().order()) {
            throw invalid("STOPS_WRONG", "Choose a pickup and a later drop-off of this trip.");
        }
    }

    /** The booking of the first request with this key, or null for a new one. A second request waits until the first has ended. */
    private UUID repeated(UUID user, String key, SeatInput in) {
        var hash = hash(in.toString());
        if (jdbc.sql("""
                INSERT INTO idempotency_keys (user_id, operation, key, request_hash) VALUES (?, 'BOOK_SEATS', ?, ?) ON CONFLICT DO NOTHING
                """).params(user, key, hash).update() == 1) {
            return null;
        }
        record Earlier(String requestHash, UUID id) {}
        var earlier = jdbc.sql("""
                SELECT request_hash, (response_body->>'id')::uuid AS id FROM idempotency_keys WHERE user_id = ? AND operation = 'BOOK_SEATS' AND key = ?
                """).params(user, key).query(Earlier.class).single();
        if (!earlier.requestHash().equals(hash)) {
            throw new ApiException(HttpStatus.CONFLICT, "KEY_REUSED", "This key was used for another booking.");
        }
        return earlier.id();
    }

    private static String hash(String text) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private String reference() {
        return "BK-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
