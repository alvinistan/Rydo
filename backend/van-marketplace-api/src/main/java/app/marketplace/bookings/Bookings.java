package app.marketplace.bookings;

import app.marketplace.bookings.BookingDto.Cancellation;
import app.marketplace.bookings.BookingDto.DriverPassenger;
import app.marketplace.bookings.BookingDto.PassengerInput;
import app.marketplace.bookings.BookingDto.PassengerView;
import app.marketplace.bookings.BookingDto.SeatInput;
import app.marketplace.bookings.BookingDto.Status;
import app.marketplace.bookings.BookingDto.StopView;
import app.marketplace.bookings.BookingDto.TripPassenger;
import app.marketplace.bookings.BookingDto.VanInput;
import app.marketplace.bookings.BookingDto.View;
import app.marketplace.common.Gender;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.inventory.Seats;
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.releases.PassengerReleases;
import app.marketplace.releases.PassengerSummary;
import app.marketplace.trips.TripCancelled;
import app.marketplace.trips.TripDriverReplaced;
import app.marketplace.trips.TripEnded;
import app.marketplace.trips.TripMoves;
import app.marketplace.trips.TripSales;
import app.marketplace.trips.TripStarted;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.sql.Types;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.OffsetDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.Collection;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Bookings of seats and of whole vans. A booking first only holds its seats. It is confirmed by a payment, and the database gives
 * each seat to one booking at most.
 */
@Service
@Transactional
public class Bookings {

    /** The text of the notice that the van may change. A new text gets a new version. */
    static final String TRANSFER_NOTICE = "2026-12";

    private static final int MOST_UNPAID = 3;
    private static final int MOST_CASH = 3;
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    /** What has to be paid, and until when the seats are kept. */
    public record Due(UUID bookingId, BigDecimal amount, Instant until) {}

    public enum Confirmation { CONFIRMED, ALREADY_CONFIRMED, NOT_POSSIBLE }

    private record Row(
            UUID id, String reference, UUID tripId, UUID passengerId, UUID pickupStopId, UUID dropoffStopId, BigDecimal fareAmount,
            UUID commissionRuleId, UUID cancellationRuleId, BookingDto.Type type, Integer passengerCount, BookingDto.PaymentMethod paymentMethod, Status status, Instant createdAt, Instant heldUntil,
            BigDecimal refundCap) {

        boolean cash() {
            return paymentMethod == BookingDto.PaymentMethod.CASH;
        }
    }

    /** Who travels in a van that is booked as a whole. Women and men are null when it is not stated. */
    public record Group(int people, Integer women, Integer men) {

        private static int stated(Integer number) {
            return number == null ? 0 : number;
        }
    }

    private record Person(UUID bookingId, UUID id, String fullName, String phone, Integer seatNo, String label, BigDecimal seatFare) {}

    private static final int REMIND_FROM = 8;
    private static final int REMIND_UNTIL = 20;

    private static final String SELECT = """
            SELECT b.id, b.reference, b.trip_id, b.passenger_id, b.pickup_stop_id, b.dropoff_stop_id, b.fare_amount, b.commission_rule_id, b.cancellation_rule_id, b.booking_type AS type,
                   b.passenger_count::int AS passenger_count, b.payment_method, b.status,
                   b.created_at, (SELECT max(h.expires_at) FROM seat_holds h WHERE h.booking_id = b.id AND h.status = 'ACTIVE') AS held_until, b.refund_cap
            FROM bookings b\s""";

    private final JdbcClient jdbc;
    private final TripSales trips;
    private final Seats seats;
    private final Moves moves;
    private final Changes changes;
    private final TripMoves tripMoves;
    private final Pricing pricing;
    private final Owners owners;
    private final PassengerReleases releases;
    private final StatusHistory history;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;
    private final Duration holdTime;
    private final ZoneId zone;
    private final SecureRandom random = new SecureRandom();

    Bookings(
            JdbcClient jdbc, TripSales trips, Seats seats, Moves moves, Changes changes, TripMoves tripMoves, Pricing pricing, Owners owners, PassengerReleases releases, StatusHistory history,
            AuditRecorder audit, ApplicationEventPublisher events, PlatformTransactionManager transactions, MarketplaceProperties properties,
            @Value("${marketplace.bookings.hold-minutes}") int holdMinutes) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.seats = seats;
        this.moves = moves;
        this.changes = changes;
        this.tripMoves = tripMoves;
        this.pricing = pricing;
        this.owners = owners;
        this.releases = releases;
        this.history = history;
        this.audit = audit;
        this.events = events;
        this.zone = properties.timeZone();
        this.transaction = new TransactionTemplate(transactions);
        this.holdTime = Duration.ofMinutes(holdMinutes);
    }

    /** @param key chosen by the app, so that a request that is sent twice makes one booking */
    View bookSeats(SeatInput in, String key) {
        var user = CurrentUser.id();
        var earlier = repeated(user, "BOOK_SEATS", key, in);
        if (earlier != null) {
            return get(earlier);
        }
        mayHoldMore(user);
        var sale = trips.seats(in.tripId());
        checkStops(sale.stops(), in.pickupStopId(), in.dropoffStopId());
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
            if (seat.ladies() && passenger.gender() != Gender.FEMALE) {
                throw invalid("LADIES_SEAT", "Seat " + seat.label() + " is kept for women.");
            }
        }
        var fare = sale.seatPrice().multiply(BigDecimal.valueOf(seatNos.size()));
        var id = insert(
                in.tripId(), BookingDto.Type.SEAT, user, in.pickupStopId(), in.dropoffStopId(), fare,
                "{\"seats\": %d, \"seatPrice\": %s}".formatted(seatNos.size(), sale.seatPrice()), null, sale.ownerId(), sale.product());
        seats.hold(in.tripId(), user, id, seatNos, heldUntil(sale.departsAt()));
        for (var passenger : in.passengers()) {
            var person = jdbc.sql("INSERT INTO booking_passengers (booking_id, full_name, phone, gender) VALUES (?, ?, ?, ?) RETURNING id")
                    .params(id, passenger.fullName().strip(), passenger.phone(), passenger.gender().name()).query(UUID.class).single();
            jdbc.sql("INSERT INTO booking_seats (booking_id, trip_id, seat_no, passenger_id, seat_fare) VALUES (?, ?, ?, ?, ?)")
                    .params(id, in.tripId(), passenger.seatNo(), person, sale.seatPrice()).update();
        }
        remember(user, "BOOK_SEATS", key, id);
        return get(id);
    }

    /** The whole van of a trip that has a fixed price for it. */
    View bookVan(VanInput in, String key) {
        var user = CurrentUser.id();
        var earlier = repeated(user, "BOOK_VAN", key, in);
        if (earlier != null) {
            return get(earlier);
        }
        mayHoldMore(user);
        var sale = trips.van(in.tripId());
        checkStops(sale.stops(), in.pickupStopId(), in.dropoffStopId());
        var id = holdVan(sale, in.pickupStopId(), in.dropoffStopId(), new Group(in.passengers(), in.women(), in.men()), in.fullName(), in.phone());
        remember(user, "BOOK_VAN", key, id);
        return get(id);
    }

    /** The van of a hire whose price was accepted by the person who is logged in. */
    @Transactional(propagation = Propagation.MANDATORY)
    public UUID hire(UUID tripId, Group passengers, String fullName, String phone) {
        mayHoldMore(CurrentUser.id());
        var sale = trips.hire(tripId);
        return holdVan(sale, sale.stops().getFirst().id(), sale.stops().getLast().id(), passengers, fullName, phone);
    }

    private UUID holdVan(TripSales.VanSale sale, UUID pickup, UUID dropoff, Group group, String fullName, String phone) {
        if (group.people() > sale.seats()) {
            throw invalid("TOO_MANY_PASSENGERS", "This van has " + sale.seats() + " passenger seats.");
        }
        if ((long) Group.stated(group.women()) + Group.stated(group.men()) > group.people()) {
            throw invalid("GROUP_WRONG", "There are more women and men than passengers.");
        }
        var user = CurrentUser.id();
        var id = insert(sale.tripId(), BookingDto.Type.WHOLE_VEHICLE, user, pickup, dropoff, sale.price(), "{\"van\": %s}".formatted(sale.price()), group.people(),
                sale.ownerId(), sale.product());
        jdbc.sql("UPDATE bookings SET women_count = :women, men_count = :men WHERE id = :id").param("women", group.women(), Types.SMALLINT).param("men", group.men(), Types.SMALLINT)
                .param("id", id).update();
        seats.holdVan(sale.tripId(), user, id, heldUntil(sale.departsAt()));
        jdbc.sql("INSERT INTO booking_passengers (booking_id, full_name, phone) VALUES (?, ?, ?)").params(id, fullName.strip(), phone).update();
        return id;
    }

    /** One user after the other, so that the limit holds for requests at the same moment. */
    private void mayHoldMore(UUID user) {
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(user).query(Integer.class).single();
        var unpaid = jdbc.sql("SELECT count(*) FROM seat_holds WHERE user_id = ? AND status = 'ACTIVE' AND expires_at > now()").param(user).query(Integer.class).single();
        if (unpaid >= MOST_UNPAID) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_UNPAID", "Pay or cancel your other bookings first.");
        }
    }

    private UUID insert(
            UUID trip, BookingDto.Type type, UUID user, UUID pickup, UUID dropoff, BigDecimal fare, String breakdown, Integer passengers, UUID owner,
            String product) {
        return insert(trip, type, user, pickup, dropoff, fare, breakdown, passengers, owner, product, null, null);
    }

    private UUID insert(
            UUID trip, BookingDto.Type type, UUID user, UUID pickup, UUID dropoff, BigDecimal fare, String breakdown, Integer passengers, UUID owner,
            String product, BigDecimal refundCap, String transferNotice) {
        var id = jdbc.sql("""
                INSERT INTO bookings (reference, trip_id, original_trip_id, passenger_id, booking_type, payment_method, pickup_stop_id, dropoff_stop_id,
                  fare_amount, fare_breakdown, passenger_count, commission_rule_id, cancellation_rule_id, refund_cap, transfer_notice_version)
                VALUES (:reference, :trip, :trip, :user, :type, 'ONLINE', :pickup, :dropoff, :fare, :breakdown::jsonb, :passengers::smallint, :commission,
                  :cancellation, :cap, :notice) RETURNING id
                """).param("reference", reference()).param("trip", trip).param("type", type.name()).param("user", user).param("pickup", pickup)
                .param("dropoff", dropoff).param("fare", fare).param("breakdown", breakdown).param("passengers", passengers, Types.INTEGER)
                .param("commission", pricing.commission(owner, product).ruleId()).param("cancellation", pricing.cancellation(owner, product).ruleId())
                .param("cap", refundCap, Types.NUMERIC).param("notice", transferNotice, Types.VARCHAR).query(UUID.class).single();
        history.record(StatusHistory.Kind.BOOKING, id, null, Status.PENDING_PAYMENT.name(), CurrentUser.id(), null);
        return id;
    }

    private Instant heldUntil(Instant departsAt) {
        var until = Instant.now().plus(holdTime);
        return until.isBefore(departsAt) ? until : departsAt;
    }

    private void remember(UUID user, String operation, String key, UUID booking) {
        jdbc.sql("""
                UPDATE idempotency_keys SET response_status = 201, response_body = jsonb_build_object('id', ?::text)
                WHERE user_id = ? AND operation = ? AND key = ?
                """).params(booking.toString(), user, operation, key).update();
    }

    @Transactional(readOnly = true)
    List<View> list() {
        return views(jdbc.sql(SELECT + "WHERE b.passenger_id = ? ORDER BY b.created_at DESC LIMIT 200").param(CurrentUser.id()).query(Row.class).list());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        return views(List.of(own(id))).getFirst();
    }

    /**
     * Gives up a booking. What comes back for a paid one follows the terms it was made under.
     *
     * @param expected the refund that the passenger was shown. The free time may have ended since then
     */
    View cancel(UUID id, BigDecimal expected) {
        var row = lockWithTrip(own(id));
        if (row.status() == Status.CONFIRMED) {
            var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
            var move = moves.views(List.of(id)).get(id);
            if (waitsForAnswer(move)) {
                throw new ApiException(HttpStatus.CONFLICT, "ANSWER_MOVE_FIRST", "Refuse the new trip instead. That gives you the refund for a move.");
            }
            var terms = cancellation(row, trip);
            if (terms == null) {
                throw new ApiException(HttpStatus.CONFLICT, "TOO_LATE_TO_CANCEL", "This trip has already left, so it cannot be cancelled.");
            }
            if (expected == null || expected.compareTo(terms.refund()) != 0) {
                throw new ApiException(HttpStatus.CONFLICT, "REFUND_CHANGED", "The refund is LKR " + terms.refund() + " now.");
            }
            endPaid(row, trip, terms.refund(), CurrentUser.id(), BookingCancelled.Reason.PASSENGER_CANCELLED);
            return get(id);
        }
        if (row.status() != Status.PENDING_PAYMENT) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        end(row, Status.CANCELLED, CurrentUser.id());
        return get(id);
    }

    /**
     * An admin cancels the booking of a passenger.
     *
     * @param byPolicy true when the terms of the booking decide the refund, and then it is what the admin was shown
     */
    void cancelByTeam(UUID id, boolean byPolicy, BigDecimal refund, String reason) {
        var row = lockWithTrip(find(id, "").orElseThrow(Bookings::notFound));
        if (row.status() == Status.PENDING_PAYMENT) {
            if (refund.signum() != 0) {
                throw invalid("REFUND_TOO_MUCH", "This is more than the passenger paid.");
            }
            end(row, Status.CANCELLED, CurrentUser.id());
            cancelledByTeam(row, byPolicy, refund, reason);
            return;
        }
        if (row.status() != Status.CONFIRMED) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
        var terms = cancellation(row, trip);
        if (terms == null) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_LATE_TO_CANCEL", "This trip has already left, so it cannot be cancelled.");
        }
        if (byPolicy && refund.compareTo(terms.refund()) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "REFUND_CHANGED", "The refund is LKR " + terms.refund() + " now.");
        }
        if (refund.signum() < 0 || refund.compareTo(row.cash() ? BigDecimal.ZERO : row.fareAmount()) > 0) {
            throw invalid("REFUND_TOO_MUCH", "This is more than the passenger paid.");
        }
        endPaid(row, trip, refund, CurrentUser.id(), BookingCancelled.Reason.TEAM_CANCELLED);
        cancelledByTeam(row, byPolicy, refund, reason);
    }

    private void cancelledByTeam(Row row, boolean byPolicy, BigDecimal refund, String reason) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "BOOKING_CANCELLED", "BOOKING", row.id(), Map.of("status", row.status().name()),
                Map.of("status", Status.CANCELLED.name(), "refund", refund, "byPolicy", byPolicy, "reason", reason)));
    }

    /** The company cancelled the trip, so everybody gets the whole fare back. */
    @EventListener
    @Transactional(propagation = Propagation.MANDATORY)
    void on(TripCancelled event) {
        var trip = trips.summaries(List.of(event.tripId())).get(event.tripId());
        var open = jdbc.sql("SELECT id FROM bookings WHERE trip_id = ? AND status IN ('CONFIRMED','PENDING_PAYMENT') ORDER BY id").param(event.tripId()).query(UUID.class).list();
        for (var id : open) {
            var row = lock(id);
            if (row.status() == Status.CONFIRMED) {
                endPaid(row, trip, row.cash() ? BigDecimal.ZERO : row.fareAmount(), CurrentUser.id(), BookingCancelled.Reason.TRIP_CANCELLED);
            } else if (row.status() == Status.PENDING_PAYMENT) {
                end(row, Status.CANCELLED, CurrentUser.id());
            }
        }
    }

    @EventListener
    @Transactional(propagation = Propagation.MANDATORY)
    void on(TripEnded event) {
        var ids = jdbc.sql("SELECT id FROM bookings WHERE trip_id = ? AND confirmed_at IS NOT NULL ORDER BY id FOR UPDATE").param(event.tripId()).query(UUID.class).list();
        for (var id : ids) {
            if (event.driven() && find(id, "").orElseThrow().status() == Status.CONFIRMED) {
                jdbc.sql("UPDATE bookings SET status = 'COMPLETED', updated_at = now() WHERE id = ?").param(id).update();
                history.record(StatusHistory.Kind.BOOKING, id, Status.CONFIRMED.name(), Status.COMPLETED.name(), CurrentUser.id(), "Trip finished");
            }
        }
        if (event.driven()) {
            ids.stream().map(id -> find(id, "").orElseThrow()).filter(row -> row.status() == Status.NO_SHOW && row.cash())
                    .forEach(row -> dropCash(row, trips.summaries(List.of(row.tripId())).get(row.tripId())));
        }
        events.publishEvent(new BookingsFinished(ids));
    }

    @EventListener
    @Transactional(propagation = Propagation.MANDATORY)
    void on(TripStarted event) {
        tell(BookingNews.Kind.STARTED, confirmed(event.tripId()));
    }

    @EventListener
    @Transactional(propagation = Propagation.MANDATORY)
    void on(TripDriverReplaced event) {
        tell(BookingNews.Kind.DRIVER_REPLACED, confirmed(event.tripId()));
    }

    /** Once, at most a day before the departure and in the daytime. Who has booked a moment ago knows it. */
    @Scheduled(fixedDelay = 600_000, initialDelay = 240_000)
    public void remind() {
        var hour = LocalTime.now(zone).getHour();
        if (hour >= REMIND_FROM && hour < REMIND_UNTIL) {
            remindNow();
        }
    }

    void remindNow() {
        tell(BookingNews.Kind.REMINDER, jdbc.sql("""
                UPDATE bookings SET reminded_at = now() WHERE id IN (
                  SELECT b.id FROM bookings b JOIN trips t ON t.id = b.trip_id
                  WHERE b.status = 'CONFIRMED' AND b.reminded_at IS NULL AND b.confirmed_at < now() - interval '6 hours'
                    AND t.status = 'PUBLISHED' AND t.departs_at > now() AND t.departs_at < now() + interval '24 hours'
                  ORDER BY b.id LIMIT 500 FOR UPDATE OF b SKIP LOCKED) RETURNING id
                """).query(UUID.class).list());
    }

    private List<UUID> confirmed(UUID tripId) {
        return jdbc.sql("SELECT id FROM bookings WHERE trip_id = ? AND status = 'CONFIRMED' ORDER BY id").param(tripId).query(UUID.class).list();
    }

    private void tell(BookingNews.Kind kind, List<UUID> ids) {
        if (ids.isEmpty()) {
            return;
        }
        var rows = jdbc.sql(SELECT + "WHERE b.id IN (:ids) ORDER BY b.id").param("ids", ids).query(Row.class).list();
        var found = trips.summaries(rows.stream().map(Row::tripId).collect(Collectors.toSet()));
        for (var row : rows) {
            var trip = found.get(row.tripId());
            events.publishEvent(new BookingNews(kind, row.id(), row.reference(), row.passengerId(), trip,
                    trip.stops().stream().filter(stop -> stop.id().equals(row.pickupStopId())).findFirst().orElseThrow()));
        }
    }

    private void dropCash(Row row, TripSales.Summary trip) {
        events.publishEvent(new CashDropped(row.id(), trip.ownerId(), row.fareAmount(), row.commissionRuleId()));
    }

    /** What the passenger gets back now, or null when the trip has left. */
    private Cancellation cancellation(Row row, TripSales.Summary trip) {
        if (row.status() != Status.CONFIRMED || !trip.status().equals("PUBLISHED") || !trip.departsAt().isAfter(Instant.now())) {
            return null;
        }
        var terms = terms(row);
        var now = Instant.now();
        var until = terms.until(trip.departsAt(), now);
        if (row.cash()) {
            return new Cancellation(BigDecimal.ZERO, BigDecimal.ZERO, BigDecimal.ZERO, until);
        }
        var refund = terms.refund(row.fareAmount(), trip.departsAt(), now);
        return new Cancellation(refund, row.fareAmount().subtract(refund), terms.percentAt(trip.departsAt(), now), until);
    }

    private Pricing.Cancellation terms(Row row) {
        return pricing.cancellation(row.cancellationRuleId()).atMost(row.refundCap());
    }

    private void endPaid(Row row, TripSales.Summary trip, BigDecimal refund, UUID actor, BookingCancelled.Reason reason) {
        seats.giveBack(row.tripId(), row.id());
        jdbc.sql("UPDATE booking_seats SET released_at = now() WHERE booking_id = ? AND released_at IS NULL").param(row.id()).update();
        cancelled(row, trip, refund, actor, reason);
    }

    private void cancelled(Row row, TripSales.Summary trip, BigDecimal refund, UUID actor, BookingCancelled.Reason reason) {
        jdbc.sql("UPDATE bookings SET status = 'CANCELLED', cancelled_at = now(), updated_at = now() WHERE id = ?").param(row.id()).update();
        history.record(StatusHistory.Kind.BOOKING, row.id(), Status.CONFIRMED.name(), Status.CANCELLED.name(), actor, reason.name());
        events.publishEvent(new BookingCancelled(row.id(), row.reference(), row.passengerId(), trip, row.fareAmount(), refund, row.cash(), row.commissionRuleId(), reason));
    }

    /** Before the details are released, and as long as the van has not left, only the numbers are there. On the road the seats and booking numbers are needed. */
    private static boolean nothingToShow(TripSales.Summary trip, boolean shown) {
        return !shown && !trip.status().equals("IN_PROGRESS") && !trip.status().equals("COMPLETED");
    }

    /** The numbers, for the driver or the company of the trip. */
    @Transactional(readOnly = true)
    PassengerSummary summary(UUID tripId, boolean driver) {
        tripOf(tripId, driver);
        return releases.summary(PassengerReleases.Service.VAN, tripId, shown(tripId, driver));
    }

    /** Whether the person who is logged in may see who travels. That it is the own trip is checked before. */
    private boolean shown(UUID tripId, boolean driver) {
        return driver ? releases.shownToDriver(tripId, CurrentUser.id()) : releases.shown(PassengerReleases.Service.VAN, tripId);
    }

    /** For the driver of the trip. Phone numbers disappear when the trip is over. */
    @Transactional(readOnly = true)
    List<DriverPassenger> passengersForDriver(UUID tripId) {
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        if (trip == null || !trips.drives(tripId, CurrentUser.id())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        var shown = shown(tripId, true);
        if (nothingToShow(trip, shown)) {
            return List.of();
        }
        var over = !trip.status().equals("PUBLISHED") && !trip.status().equals("IN_PROGRESS");
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW')").param(tripId).query(Row.class).list();
        var people = people(rows.stream().map(Row::id).toList());
        return rows.stream().flatMap(row -> people.get(row.id()).stream().map(person -> Map.entry(person.seatNo() == null ? 0 : person.seatNo(), new DriverPassenger(
                        row.reference(), person.label(), row.passengerCount() == null ? 1 : row.passengerCount(), shown ? person.fullName() : null, over || !shown ? null : person.phone(),
                        shown ? stop(trip, row.pickupStopId()) : null, shown ? stop(trip, row.dropoffStopId()) : null))))
                .sorted(Map.Entry.comparingByKey()).map(Map.Entry::getValue).toList();
    }

    /** Who travels on a trip of the company that is logged in. */
    @Transactional(readOnly = true)
    List<TripPassenger> passengers(UUID tripId) {
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        if (trip == null || !trip.ownerId().equals(owners.current().id())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        var shown = shown(tripId, false);
        if (nothingToShow(trip, shown)) {
            return List.of();
        }
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW')").param(tripId).query(Row.class).list();
        var ids = rows.stream().map(Row::id).toList();
        var people = people(ids);
        var arrivals = moves.arrivals(ids, tripId);
        var views = moves.views(arrivals.keySet());
        return rows.stream().flatMap(row -> people.get(row.id()).stream().map(person -> {
                    var arrival = arrivals.get(row.id());
                    var move = arrival == null ? null : views.get(row.id());
                    var seatCount = BigDecimal.valueOf(person.seatNo() == null ? 1 : people.get(row.id()).size());
                    var paid = person.seatNo() == null ? row.fareAmount() : person.seatFare();
                    var gets = row.cash() && row.status() == Status.NO_SHOW ? BigDecimal.ZERO : arrival == null ? paid.subtract(pricing.share(paid, row.commissionRuleId())) : arrival.divide(seatCount, 2, RoundingMode.HALF_UP);
                    return Map.entry(person.seatNo() == null ? 0 : person.seatNo(), new TripPassenger(
                            row.reference(), person.label(), row.passengerCount() == null ? 1 : row.passengerCount(), shown ? person.fullName() : null, shown ? person.phone() : null,
                            shown ? stop(trip, row.pickupStopId()) : null, shown ? stop(trip, row.dropoffStopId()) : null, arrival == null ? paid : null, row.cash(), row.status() == Status.NO_SHOW, gets,
                            move == null ? null : move.answer(), move == null ? null : move.answerBy()));
                }))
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
        var change = changes.of(bookingId).orElse(null);
        if (change != null && !change.waiting()) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_NOT_PAYABLE", "The seats are no longer held for this booking.");
        }
        // Only passengers with single seats can be moved to another van.
        if (row.type() == BookingDto.Type.WHOLE_VEHICLE) {
            return new Due(row.id(), row.fareAmount(), row.heldUntil());
        }
        if (!TRANSFER_NOTICE.equals(transferNotice)) {
            throw invalid("NOTICE_NOT_ACCEPTED", "Please read and accept the notice that your van may change.");
        }
        jdbc.sql("UPDATE bookings SET transfer_notice_version = coalesce(transfer_notice_version, ?) WHERE id = ?").params(TRANSFER_NOTICE, bookingId).update();
        return new Due(row.id(), change == null ? row.fareAmount() : change.rest(), row.heldUntil());
    }

    /**
     * Confirms the booking of the person who is logged in without a payment, because that person pays the driver.
     *
     * @return the cash that is due, or nothing when the booking was confirmed for cash before
     */
    public Optional<Due> confirmForCash(UUID bookingId, String transferNotice) {
        var user = CurrentUser.id();
        // One request after the other, so that the limit holds.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(user).query(Integer.class).single();
        var row = lockWithTrip(own(bookingId));
        if (row.cash() && row.status() == Status.CONFIRMED) {
            return Optional.empty();
        }
        var due = due(bookingId, transferNotice);
        var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
        if (!pricing.cashAllowed(trip.ownerId(), trip.product()) || changes.of(bookingId).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "CASH_NOT_ALLOWED", "This trip can only be paid online.");
        }
        var open = jdbc.sql("SELECT count(*) FROM bookings WHERE passenger_id = ? AND payment_method = 'CASH' AND status = 'CONFIRMED'").param(user).query(Integer.class).single();
        if (open >= MOST_CASH) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_CASH", "You already have " + MOST_CASH + " bookings to pay in cash. Pay this one online.");
        }
        jdbc.sql("UPDATE bookings SET payment_method = 'CASH', updated_at = now() WHERE id = ?").param(bookingId).update();
        if (confirm(bookingId) != Confirmation.CONFIRMED) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_NOT_PAYABLE", "The seats are no longer held for this booking.");
        }
        return Optional.of(due);
    }

    /** The booking of the person who is logged in for a van that was reserved for one group. */
    @Transactional(readOnly = true)
    public Optional<UUID> ownOnTrip(UUID tripId) {
        return jdbc.sql("""
                SELECT id FROM bookings WHERE trip_id = ? AND passenger_id = ? AND booking_type = 'WHOLE_VEHICLE'
                  AND status NOT IN ('CANCELLED','EXPIRED')
                """).params(tripId, CurrentUser.id()).query(UUID.class).optional();
    }

    /**
     * A booking that is paid to the driver.
     *
     * @param fullName null before the passenger details are released
     */
    public record CashPassenger(UUID bookingId, String reference, UUID passengerUserId, String fullName, String seats) {}

    public record CashTrip(UUID ownerId, String company, boolean started, List<CashPassenger> passengers) {}

    /**
     * Who pays the driver on this trip.
     *
     * @param driver whether the person who is logged in must be the driver of the trip, and not its company
     */
    @Transactional(readOnly = true)
    public CashTrip cashOnTrip(UUID tripId, boolean driver) {
        var trip = tripOf(tripId, driver);
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.payment_method = 'CASH' AND b.status IN ('CONFIRMED','COMPLETED') ORDER BY b.created_at").param(tripId)
                .query(Row.class).list();
        var people = people(rows.stream().map(Row::id).toList());
        var shown = shown(tripId, driver);
        return new CashTrip(trip.ownerId(), trip.company(), trip.status().equals("IN_PROGRESS") || trip.status().equals("COMPLETED"), rows.stream().map(row -> {
            var group = people.get(row.id());
            return new CashPassenger(row.id(), row.reference(), row.passengerId(), shown ? group.getFirst().fullName() : null,
                    group.stream().map(Person::label).filter(Objects::nonNull).collect(Collectors.joining(", ")));
        }).toList());
    }

    /**
     * A booking at the door of the van.
     *
     * @param seats the name of the seat of each passenger. A whole van has none
     */
    public record AtTheDoor(UUID bookingId, String reference, boolean cash, boolean missed, Map<UUID, String> seats) {}

    /** @param open whether passengers can board now */
    public record Door(boolean open, List<AtTheDoor> bookings) {}

    /** @param driver whether the person who is logged in must be the driver of the trip, and not its company */
    @Transactional(readOnly = true)
    public Door door(UUID tripId, boolean driver) {
        var trip = tripOf(tripId, driver);
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') ORDER BY b.created_at").param(tripId).query(Row.class).list();
        var people = people(rows.stream().map(Row::id).toList());
        return new Door(trip.status().equals("IN_PROGRESS"), rows.stream().map(row -> new AtTheDoor(
                row.id(), row.reference(), row.cash(), row.status() == Status.NO_SHOW,
                people.get(row.id()).stream().filter(person -> person.label() != null).collect(Collectors.toMap(Person::id, Person::label)))).toList());
    }

    /** Lets this booking wait at the door of an own trip of the driver, and takes back that nobody came. False when it travels elsewhere or not at all. */
    @Transactional(propagation = Propagation.MANDATORY)
    public boolean comes(UUID tripId, UUID bookingId) {
        onTheRoad(tripId);
        var row = lock(bookingId);
        if (!row.tripId().equals(tripId) || row.status() != Status.CONFIRMED && row.status() != Status.NO_SHOW) {
            return false;
        }
        if (row.status() == Status.NO_SHOW) {
            change(row, Status.CONFIRMED, "The passenger came after all");
        }
        return true;
    }

    /** Nobody of this booking came. The company can still say so after the trip when the passenger wanted to pay the driver. */
    public void missed(UUID tripId, String reference, boolean driver) {
        var trip = tripOf(tripId, driver);
        var running = trips.onTheRoad(tripId);
        var row = lock(onTrip(tripId, reference));
        if (row.status() == Status.NO_SHOW) {
            return;
        }
        var late = !driver && row.cash() && row.status() == Status.COMPLETED;
        if (!late && !running) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_STARTED", "This is possible only during the trip.");
        }
        events.publishEvent(new BookingMissed(row.id(), row.reference(), row.passengerId(), trip, row.cash()));
        change(row, Status.NO_SHOW, "The passenger did not come");
        if (late) {
            dropCash(row, trip);
        }
    }

    private void onTheRoad(UUID tripId) {
        if (!trips.onTheRoad(tripId)) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_STARTED", "This is possible only during the trip.");
        }
    }

    private UUID onTrip(UUID tripId, String reference) {
        return jdbc.sql("SELECT id FROM bookings WHERE trip_id = ? AND reference = upper(?) AND status IN ('CONFIRMED','COMPLETED','NO_SHOW')").params(tripId, reference.strip())
                .query(UUID.class).optional().orElseThrow(Bookings::notFound);
    }

    private void change(Row row, Status to, String reason) {
        jdbc.sql("UPDATE bookings SET status = ?, updated_at = now() WHERE id = ?").params(to.name(), row.id()).update();
        history.record(StatusHistory.Kind.BOOKING, row.id(), row.status().name(), to.name(), CurrentUser.id(), reason);
    }

    /** The trip, for its driver or its company. */
    private TripSales.Summary tripOf(UUID tripId, boolean driver) {
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        if (trip == null || !(driver ? trips.drives(tripId, CurrentUser.id()) : trip.ownerId().equals(owners.current().id()))) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
        return trip;
    }

    /** A whole van that somebody has booked. */
    public record HiredVan(UUID bookingId, String reference, UUID passengerUserId, BigDecimal fare, TripSales.Summary trip) {}

    /** The group that hired the whole van of this trip. */
    @Transactional(readOnly = true)
    public Optional<HiredVan> hiredVan(UUID tripId) {
        return jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.booking_type = 'WHOLE_VEHICLE' AND b.status IN ('CONFIRMED','COMPLETED')").param(tripId)
                .query(Row.class).optional().map(this::hired);
    }

    @Transactional(readOnly = true)
    public Optional<HiredVan> hiredVanOf(UUID bookingId) {
        return find(bookingId, "").filter(row -> row.type() == BookingDto.Type.WHOLE_VEHICLE)
                .filter(row -> row.status() == Status.CONFIRMED || row.status() == Status.COMPLETED).map(this::hired);
    }

    private HiredVan hired(Row row) {
        return new HiredVan(row.id(), row.reference(), row.passengerId(), row.fareAmount(), trips.summaries(List.of(row.tripId())).get(row.tripId()));
    }

    /** Where somebody travels. */
    public record Ride(UUID bookingId, UUID tripId, UUID dropoffStopId) {}

    /** Only of bookings that are confirmed, or whose trip has ended. */
    @Transactional(readOnly = true)
    public Map<UUID, Ride> rides(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql("SELECT id AS booking_id, trip_id, dropoff_stop_id FROM bookings WHERE id IN (:ids) AND status IN ('CONFIRMED','COMPLETED')").param("ids", ids)
                .query(Ride.class).list().stream().collect(Collectors.toMap(Ride::bookingId, ride -> ride));
    }

    /** A booking whose passenger was on a trip that has ended. */
    public record Travelled(UUID bookingId, String reference, UUID passengerId, UUID ownerId, UUID tripId, Instant finishedAt) {}

    private static final String TRAVELLED = """
            SELECT b.id AS booking_id, b.reference, b.passenger_id, t.owner_id, b.trip_id, t.actual_completed_at AS finished_at
            FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.status = 'COMPLETED' AND t.actual_completed_at IS NOT NULL AND""";

    @Transactional(readOnly = true)
    public Map<UUID, Travelled> travelled(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql(TRAVELLED + " b.id IN (:ids)").param("ids", ids).query(Travelled.class).list().stream()
                .collect(Collectors.toMap(Travelled::bookingId, one -> one));
    }

    @Transactional(readOnly = true)
    public List<UUID> travelledSince(UUID passengerId, Instant since) {
        return jdbc.sql(TRAVELLED + " b.passenger_id = ? AND t.actual_completed_at > ? ORDER BY t.actual_completed_at DESC")
                .params(passengerId, OffsetDateTime.ofInstant(since, ZoneOffset.UTC)).query(Travelled.class).list().stream().map(Travelled::bookingId).toList();
    }

    /** Refuses the booking of somebody else. */
    @Transactional(readOnly = true)
    public UUID tripOfOwn(UUID bookingId) {
        return find(bookingId, "").filter(row -> row.passengerId().equals(CurrentUser.id())).map(Row::tripId).orElseThrow(Bookings::notFound);
    }

    @Transactional(readOnly = true)
    public String referenceOf(UUID bookingId) {
        return find(bookingId, "").map(Row::reference).orElseThrow(Bookings::notFound);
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
        var change = changes.of(bookingId).orElse(null);
        var earlierTrip = change == null ? null : find(change.fromBookingId(), "").orElseThrow().tripId();
        if (earlierTrip != null) {
            tripMoves.lock(earlierTrip, tripId);
        }
        // The trip first and then the booking, like everywhere else.
        var runs = trips.stillRuns(tripId);
        var row = lock(bookingId);
        if (row.status() == Status.CONFIRMED || row.status() == Status.COMPLETED || row.status() == Status.NO_SHOW) {
            return Confirmation.ALREADY_CONFIRMED;
        }
        var people = people(List.of(bookingId)).get(bookingId);
        if (!runs || row.status() == Status.CANCELLED || change != null && !stillWorthIt(change, earlierTrip)) {
            return Confirmation.NOT_POSSIBLE;
        }
        var sold = row.type() == BookingDto.Type.WHOLE_VEHICLE ? seats.sellVan(tripId, bookingId)
                : seats.sell(tripId, bookingId, people.stream().map(Person::seatNo).collect(Collectors.toSet()));
        if (!sold) {
            return Confirmation.NOT_POSSIBLE;
        }
        jdbc.sql("UPDATE bookings SET status = 'CONFIRMED', confirmed_at = now(), updated_at = now() WHERE id = ?").param(bookingId).update();
        history.record(StatusHistory.Kind.BOOKING, bookingId, row.status().name(), Status.CONFIRMED.name(), null,
                change != null ? "Takes the place of " + change.fromReference() : row.cash() ? "Pays the driver" : "Paid");
        if (change != null) {
            replace(change);
        }
        var trip = trips.summaries(List.of(tripId)).get(tripId);
        events.publishEvent(new BookingConfirmed(
                bookingId, row.reference(), row.passengerId(), trip, stop(trip, row.pickupStopId()).at(),
                people.stream().map(person -> new BookingConfirmed.Traveller(person.id(), person.seatNo(), person.label())).toList(),
                row.fareAmount(), row.cash(), row.commissionRuleId()));
        if (change != null && change.credit().compareTo(change.price()) > 0) {
            events.publishEvent(new PriceDifference(bookingId, change.credit().subtract(change.price())));
        }
        return Confirmation.CONFIRMED;
    }

    /** Whether the earlier booking or the held ticket can still pay for the new one. */
    private boolean stillWorthIt(Changes.Change change, UUID earlierTrip) {
        if (!change.waiting()) {
            return false;
        }
        if (change.holdId() != null) {
            return changes.lock(change.holdId()).status().equals("HELD");
        }
        var runs = trips.stillRuns(earlierTrip);
        var earlier = lock(change.fromBookingId());
        return runs && earlier.status() == Status.CONFIRMED && earlier.tripId().equals(earlierTrip);
    }

    private void replace(Changes.Change change) {
        var earlier = lock(change.fromBookingId());
        var trip = trips.summaries(List.of(earlier.tripId())).get(earlier.tripId());
        if (change.holdId() == null) {
            endPaid(earlier, trip, earlier.fareAmount(), null, BookingCancelled.Reason.CHANGED);
        } else {
            changes.endHold(change.holdId(), ChangeDto.HoldStatus.USED);
            events.publishEvent(new HoldEnded(earlier.id(), trip.ownerId(), earlier.fareAmount(), earlier.fareAmount(), false, earlier.commissionRuleId()));
        }
        changes.done(change);
    }

    // ---- for passengers who move their seats or hold their ticket

    /** @param percent what would come back after cancelling now */
    record Paid(
            UUID id, String reference, UUID passengerId, UUID commissionRuleId, UUID pickupStopId, UUID dropoffStopId, BigDecimal fare, BigDecimal percent, TripSales.Summary trip) {}

    /** A paid seat booking before its departure. Nobody else can change it until the transaction ends. */
    @Transactional(propagation = Propagation.MANDATORY)
    Paid paidSeats(UUID id) {
        var row = lockWithTrip(find(id, "").orElseThrow(Bookings::notFound));
        var trip = trips.summaries(List.of(row.tripId())).get(row.tripId());
        var terms = cancellation(row, trip);
        if (row.type() != BookingDto.Type.SEAT || row.cash()) {
            throw new ApiException(HttpStatus.CONFLICT, "CHANGE_NOT_POSSIBLE", "Only seats that are paid online can be moved or held.");
        }
        if (terms == null) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        if (waitsForAnswer(moves.views(List.of(id)).get(id))) {
            throw new ApiException(HttpStatus.CONFLICT, "ANSWER_MOVE_FIRST", "Answer the move of the company first.");
        }
        return new Paid(row.id(), row.reference(), row.passengerId(), row.commissionRuleId(), row.pickupStopId(), row.dropoffStopId(), row.fareAmount(), terms.percent(), trip);
    }

    private static boolean waitsForAnswer(TransferDto.Move move) {
        return move != null && move.answer() == TransferDto.Answer.WAITING && move.mayRefuse();
    }

    /** Whoever travels on a booking, by seat. */
    record Traveller(UUID id, String fullName, String phone, String gender) {}

    @Transactional(readOnly = true)
    List<Traveller> travellers(UUID bookingId) {
        return jdbc.sql("""
                SELECT p.id, p.full_name, p.phone, p.gender FROM booking_passengers p WHERE p.booking_id = ?
                ORDER BY (SELECT min(s.seat_no) FROM booking_seats s WHERE s.passenger_id = p.id), p.id
                """).param(bookingId).query(Traveller.class).list();
    }

    /**
     * Holds seats on another trip for the same people. The booking waits for its payment, also when nothing is left to pay.
     *
     * @param percent  the most that comes back when the new booking is cancelled
     * @param holdTime null for the usual time
     */
    @Transactional(propagation = Propagation.MANDATORY)
    UUID bookAgain(UUID earlierId, UUID tripId, BigDecimal price, BigDecimal percent, Duration holdTime) {
        var earlier = find(earlierId, "").orElseThrow();
        if (holdTime == null) {
            mayHoldMore(earlier.passengerId());
        }
        var sale = trips.seats(tripId);
        var people = travellers(earlierId);
        var fare = sale.seatPrice().multiply(BigDecimal.valueOf(people.size()));
        if (fare.compareTo(price) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "PRICE_CHANGED", "The price is LKR " + fare + " now.");
        }
        var stops = tripMoves.sameStops(earlier.pickupStopId(), earlier.dropoffStopId(), tripId);
        var chosen = SeatChoice.choose(people.stream().map(person -> Gender.FEMALE.name().equals(person.gender())).toList(), SeatChoice.free(seats.ofTrip(tripId)));
        var id = insert(
                tripId, BookingDto.Type.SEAT, earlier.passengerId(), stops.pickup(), stops.dropoff(), fare,
                "{\"seats\": %d, \"seatPrice\": %s}".formatted(people.size(), sale.seatPrice()), null, sale.ownerId(), sale.product(), percent, TRANSFER_NOTICE);
        var until = Instant.now().plus(holdTime == null ? this.holdTime : holdTime);
        seats.hold(tripId, earlier.passengerId(), id, chosen.stream().map(Seats.Seat::seatNo).collect(Collectors.toSet()), until.isBefore(sale.departsAt()) ? until : sale.departsAt());
        for (int i = 0; i < chosen.size(); i++) {
            var traveller = people.get(i);
            var person = jdbc.sql("INSERT INTO booking_passengers (booking_id, full_name, phone, gender) VALUES (?, ?, ?, ?) RETURNING id")
                    .params(id, traveller.fullName(), traveller.phone(), traveller.gender()).query(UUID.class).single();
            jdbc.sql("INSERT INTO booking_seats (booking_id, trip_id, seat_no, passenger_id, seat_fare) VALUES (?, ?, ?, ?, ?)")
                    .params(id, tripId, chosen.get(i).seatNo(), person, sale.seatPrice()).update();
        }
        return id;
    }

    /** Frees the seats of an earlier try to change this booking. */
    @Transactional(propagation = Propagation.MANDATORY)
    void dropWaitingChange(UUID bookingId) {
        changes.waitingFrom(bookingId).ifPresent(change -> end(lock(change.toBookingId()), Status.CANCELLED, CurrentUser.id()));
    }

    /** Ends a paid booking whose ticket is held. Its money waits. */
    @Transactional(propagation = Propagation.MANDATORY)
    void endForHold(Paid paid) {
        endPaid(lock(paid.id()), paid.trip(), BigDecimal.ZERO, CurrentUser.id(), BookingCancelled.Reason.HELD);
    }

    /** The held ticket is not used any more. What the passenger does not get back is earned as after a cancellation. */
    @Transactional(propagation = Propagation.MANDATORY)
    void holdPaidOut(UUID bookingId, BigDecimal refund) {
        var row = lock(bookingId);
        events.publishEvent(new HoldEnded(
                bookingId, trips.summaries(List.of(row.tripId())).get(row.tripId()).ownerId(), row.fareAmount(), refund, true, row.commissionRuleId()));
    }

    @Transactional(readOnly = true)
    UUID idOf(String reference) {
        return jdbc.sql("SELECT id FROM bookings WHERE reference = ?").param(reference).query(UUID.class).optional().orElseThrow(Bookings::notFound);
    }

    @Transactional(readOnly = true)
    UUID passengerOf(UUID bookingId) {
        return find(bookingId, "").map(Row::passengerId).orElseThrow(Bookings::notFound);
    }

    /** A booking for an admin, or of the person who is logged in. */
    @Transactional(readOnly = true)
    View view(UUID id) {
        return views(List.of(find(id, "").orElseThrow(Bookings::notFound))).getFirst();
    }

    @Transactional(readOnly = true)
    List<View> ofPassenger(UUID userId) {
        return views(jdbc.sql(SELECT + "WHERE b.passenger_id = ? ORDER BY b.created_at DESC LIMIT 500").param(userId).query(Row.class).list());
    }

    /** The passenger did not want to travel on the trip that the booking was moved to. Its seats are free already. */
    void refused(UUID bookingId, BigDecimal refund, UUID actor) {
        var row = lock(bookingId);
        cancelled(row, trips.summaries(List.of(row.tripId())).get(row.tripId()), refund, actor, BookingCancelled.Reason.MOVE_REFUSED);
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
                var row = lockWithTrip(find(id, "").orElseThrow());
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
        changes.ended(row.id());
        events.publishEvent(new BookingEnded(row.id(), row.tripId()));
    }

    // ---- reading

    private Optional<Row> find(UUID id, String lock) {
        return jdbc.sql(SELECT + "WHERE b.id = ?" + lock).param(id).query(Row.class).optional();
    }

    private Row lock(UUID id) {
        return find(id, " FOR UPDATE OF b").orElseThrow(Bookings::notFound);
    }

    /** The trip first and then the booking, like everywhere else. */
    private Row lockWithTrip(Row row) {
        trips.stillRuns(row.tripId());
        return lock(row.id());
    }

    private Row own(UUID id) {
        return find(id, "").filter(row -> row.passengerId().equals(CurrentUser.id())).orElseThrow(Bookings::notFound);
    }

    private Map<UUID, List<Person>> people(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT p.booking_id, p.id, p.full_name, p.phone, s.seat_no::int AS seat_no, t.label, s.seat_fare
                FROM booking_passengers p LEFT JOIN booking_seats s ON s.passenger_id = p.id AND s.released_at IS NULL
                LEFT JOIN trip_seats t ON t.trip_id = s.trip_id AND t.seat_no = s.seat_no
                WHERE p.booking_id IN (:ids) ORDER BY s.seat_no
                """).param("ids", bookings).query(Person.class).list().stream().collect(Collectors.groupingBy(Person::bookingId));
    }

    private List<View> views(List<Row> rows) {
        var people = people(rows.stream().map(Row::id).toList());
        var found = trips.summaries(rows.stream().map(Row::tripId).collect(Collectors.toSet()));
        var ids = rows.stream().map(Row::id).toList();
        var moved = moves.views(ids);
        var replaces = changes.by(ids);
        var replacedBy = changes.after(ids);
        var holds = changes.holds(ids);
        var settings = changes.settings();
        return rows.stream().map(row -> {
            var trip = found.get(row.tripId());
            var travellers = people.getOrDefault(row.id(), List.of());
            var sold = row.status() == Status.CONFIRMED || row.status() == Status.COMPLETED || row.status() == Status.NO_SHOW;
            var change = replaces.get(row.id());
            var open = row.status() == Status.PENDING_PAYMENT;
            return new View(
                    row.id(), row.reference(), row.type(), row.status(), row.tripId(), trip.product(), trip.company(), trip.vehicle(),
                    sold ? trip.registrationNumber() : null, sold ? trip.driver() : null, trip.from(), trip.to(), trip.departsAt(), trip.arrivesAt(),
                    stop(trip, row.pickupStopId()), stop(trip, row.dropoffStopId()),
                    travellers.stream().map(p -> new PassengerView(p.seatNo(), p.label(), p.fullName(), p.phone())).toList(),
                    row.passengerCount() == null ? travellers.size() : row.passengerCount(), seatPrice(row, travellers), row.fareAmount(), row.paymentMethod(),
                    open && change == null && pricing.cashAllowed(trip.ownerId(), trip.product()), open ? row.heldUntil() : null,
                    terms(row).steps(), cancellation(row, trip), row.createdAt(), moved.get(row.id()), options(row, trip, moved.get(row.id()), settings),
                    !open ? null : change == null ? row.fareAmount() : change.rest(), change == null ? null : change.credit().min(change.price()),
                    change == null ? null : new ChangeDto.Link(change.fromBookingId(), change.fromReference()), replacedBy.get(row.id()), holds.get(row.id()));
        }).toList();
    }

    private static ChangeDto.Options options(Row row, TripSales.Summary trip, TransferDto.Move move, Changes.Settings settings) {
        if (row.type() != BookingDto.Type.SEAT || row.cash() || row.status() != Status.CONFIRMED || !trip.status().equals("PUBLISHED")) {
            return null;
        }
        var now = Instant.now();
        var free = !waitsForAnswer(move);
        var moveUntil = Moves.before(trip.departsAt(), settings.moveUntilHours());
        var holdUntil = Moves.before(trip.departsAt(), settings.holdUntilHours());
        return new ChangeDto.Options(free && settings.move() && now.isBefore(moveUntil), moveUntil, free && settings.hold() && now.isBefore(holdUntil), holdUntil, settings.tokenMonths());
    }

    /** Every seat of a booking has the same price. A cancelled booking has no seats any more. */
    private static BigDecimal seatPrice(Row row, List<Person> travellers) {
        return row.type() == BookingDto.Type.WHOLE_VEHICLE ? null : row.fareAmount().divide(BigDecimal.valueOf(travellers.size()), 2, RoundingMode.HALF_UP);
    }

    private static StopView stop(TripSales.Summary trip, UUID id) {
        return trip.stops().stream().filter(stop -> stop.id().equals(id)).findFirst().map(stop -> new StopView(stop.place(), stop.at())).orElseThrow();
    }

    // ---- checks

    private static void checkStops(List<TripSales.Stop> stops, UUID pickup, UUID dropoff) {
        var on = stops.stream().filter(stop -> stop.id().equals(pickup) && stop.pickup()).findFirst();
        var off = stops.stream().filter(stop -> stop.id().equals(dropoff) && !stop.pickup()).findFirst();
        if (on.isEmpty() || off.isEmpty() || on.get().order() >= off.get().order()) {
            throw invalid("STOPS_WRONG", "Choose a pickup and a later drop-off of this trip.");
        }
    }

    /** The booking of the first request with this key, or null for a new one. A second request waits until the first has ended. */
    private UUID repeated(UUID user, String operation, String key, Record in) {
        var hash = hash(in.toString());
        if (jdbc.sql("""
                INSERT INTO idempotency_keys (user_id, operation, key, request_hash) VALUES (?, ?, ?, ?) ON CONFLICT DO NOTHING
                """).params(user, operation, key, hash).update() == 1) {
            return null;
        }
        record Earlier(String requestHash, UUID id) {}
        var earlier = jdbc.sql("""
                SELECT request_hash, (response_body->>'id')::uuid AS id FROM idempotency_keys WHERE user_id = ? AND operation = ? AND key = ?
                """).params(user, operation, key).query(Earlier.class).single();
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
