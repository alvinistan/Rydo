package app.marketplace.carsharing;

import static app.marketplace.carsharing.CarTripRepository.time;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.carsharing.CarBookingDto.Cancellation;
import app.marketplace.carsharing.CarBookingDto.Input;
import app.marketplace.carsharing.CarBookingDto.PassengerInput;
import app.marketplace.carsharing.CarBookingDto.PassengerView;
import app.marketplace.carsharing.CarBookingDto.Presence;
import app.marketplace.carsharing.CarBookingDto.Status;
import app.marketplace.carsharing.CarBookingDto.StopView;
import app.marketplace.carsharing.CarBookingDto.TicketStatus;
import app.marketplace.carsharing.CarBookingDto.TicketView;
import app.marketplace.carsharing.CarBookingDto.TripPassenger;
import app.marketplace.carsharing.CarBookingDto.View;
import app.marketplace.carsharing.CarTripDto.Wish;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.Gender;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.idempotency.Idempotency;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.SecretBox;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.payments.CarBookingPayments;
import app.marketplace.pricing.Pricing;
import app.marketplace.refunds.CarRefunds;
import app.marketplace.releases.PassengerReleases;
import app.marketplace.releases.PassengerSummary;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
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
 * Seats in shared cars. A booking first only holds its seats, and a payment confirms it. Everything that changes a booking
 * locks the trip first, so two people never get the same seat.
 */
@Service
@Transactional
class CarBookings implements CarBookingPayments {

    private static final String PRODUCT = CarTripWriter.PRODUCT;
    private static final int MOST_UNPAID = 3;
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    /** Cars are late sometimes. Phone numbers stay visible for this long after the planned arrival. */
    private static final Duration AFTER_ARRIVAL = Duration.ofHours(6);

    private record Row(
            UUID id, String reference, UUID tripId, UUID passengerId, BigDecimal seatPrice, BigDecimal fareAmount, BigDecimal passengerFee, UUID pickupStopId,
            UUID dropoffStopId, UUID commissionRuleId, UUID cancellationRuleId, Status status, Instant holdExpiresAt, Instant createdAt) {

        boolean paid() {
            return status == Status.CONFIRMED || status == Status.COMPLETED || status == Status.NO_SHOW;
        }

        boolean held() {
            return status == Status.PENDING_PAYMENT && holdExpiresAt.isAfter(Instant.now());
        }

        BigDecimal total() {
            return fareAmount.add(passengerFee);
        }
    }

    private record Person(UUID bookingId, int seatNo, String label, String fullName, String phone) {}

    private record Ticket(UUID id, UUID bookingId, TicketStatus status) {}

    private static final String SELECT = """
            SELECT b.id, b.reference, b.trip_id, b.passenger_id, b.seat_price, b.fare_amount, b.passenger_fee, b.pickup_stop_id, b.dropoff_stop_id,
                   b.commission_rule_id, b.cancellation_rule_id, b.status, b.hold_expires_at, b.created_at
            FROM cs_bookings b\s""";

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTripSearch search;
    private final Pricing pricing;
    private final BusinessRules rules;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final CarRefunds refunds;
    private final CarMoney money;
    private final CarReviews reviews;
    private final PassengerReleases releases;
    private final Idempotency idempotency;
    private final StatusHistory history;
    private final SecretBox secrets;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;
    private final SecureRandom random = new SecureRandom();

    CarBookings(
            JdbcClient jdbc, CarTripRepository trips, CarTripSearch search, Pricing pricing, BusinessRules rules, Owners owners, Drivers drivers,
            TripVehicles vehicles, Places places, CarRefunds refunds, CarMoney money, CarReviews reviews, PassengerReleases releases, Idempotency idempotency, StatusHistory history, SecretBox secrets, ApplicationEventPublisher events,
            PlatformTransactionManager transactions) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.search = search;
        this.pricing = pricing;
        this.rules = rules;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.refunds = refunds;
        this.money = money;
        this.reviews = reviews;
        this.releases = releases;
        this.idempotency = idempotency;
        this.history = history;
        this.secrets = secrets;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
    }

    /** @param key chosen by the app, so that a request that is sent twice makes one booking */
    View book(Input in, String key) {
        var user = CurrentUser.id();
        var earlier = idempotency.earlier(user, "BOOK_CAR_SEATS", key, in);
        if (earlier.isPresent()) {
            return get(earlier.get());
        }
        trips.requireNotBarred(user);
        mayHoldMore(user);
        trips.lock(in.tripId()).orElseThrow(CarBookings::notOnSale);
        // The same checks as on the page of the trip: still on sale, and the owner and the car still approved.
        var seats = search.detail(in.tripId()).seats().stream().collect(Collectors.toMap(CarTripDto.SeatView::seatNo, seat -> seat));
        var trip = trips.find(in.tripId()).orElseThrow();
        if (Stream.of(owners.find(trip.ownerId()).orElseThrow().userId(), drivers.find(trip.driverId()).orElseThrow().userId()).anyMatch(user::equals)) {
            throw new ApiException(HttpStatus.CONFLICT, "OWN_TRIP", "You cannot book a seat in your own car.");
        }
        // The app sends the price that the passenger saw. It is only compared: what is charged is the published price.
        if (in.seatPrice().compareTo(trip.seatPrice()) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "PRICE_CHANGED", "This is no longer the price. Load the trip again.");
        }
        if (trip.wishes().contains(Wish.WOMEN_ONLY) && in.passengers().stream().anyMatch(one -> one.gender() != Gender.FEMALE)) {
            throw invalid("WOMEN_ONLY", "This trip is for women only.");
        }
        checkStops(trips.stops(List.of(trip.id())).get(trip.id()), in.pickupStopId(), in.dropoffStopId());
        var seatNos = in.passengers().stream().map(PassengerInput::seatNo).collect(Collectors.toSet());
        if (seatNos.size() != in.passengers().size() || !seats.keySet().containsAll(seatNos)) {
            throw invalid("SEATS_WRONG", "Each passenger needs a different seat of this car.");
        }
        if (in.passengers().stream().anyMatch(one -> seats.get(one.seatNo()).ladies() && one.gender() != Gender.FEMALE)) {
            throw invalid("LADIES_SEAT", "This seat is kept for women.");
        }
        var id = insert(trip, in, user);
        for (var passenger : in.passengers()) {
            jdbc.sql("INSERT INTO cs_booking_passengers (booking_id, seat_no, full_name, phone, gender) VALUES (?, ?, ?, ?, ?)")
                    .params(id, passenger.seatNo(), passenger.fullName().strip(), passenger.phone(), passenger.gender().name()).update();
        }
        if (!take(id, trip.id())) {
            throw new ApiException(HttpStatus.CONFLICT, "SEAT_TAKEN", "One of these seats is not free any more. Choose another one.");
        }
        idempotency.remember(user, "BOOK_CAR_SEATS", key, id);
        return get(id);
    }

    private UUID insert(Trip trip, Input in, UUID user) {
        var until = Instant.now().plusSeconds(number("CS_SEAT_HOLD", trip.ownerId(), "minutes").multiply(BigDecimal.valueOf(60)).longValue());
        var id = jdbc.sql("""
                INSERT INTO cs_bookings (reference, trip_id, passenger_id, seat_count, seat_price, fare_amount, passenger_fee, pickup_stop_id, dropoff_stop_id,
                  commission_rule_id, cancellation_rule_id, hold_expires_at)
                VALUES (:reference, :trip, :user, :seats, :price, :fare, :fee, :pickup, :dropoff, :commission, :cancellation,
                  LEAST(:until::timestamptz, now() + make_interval(mins => :minutes))) RETURNING id
                """).param("reference", reference()).param("trip", trip.id()).param("user", user).param("seats", in.passengers().size())
                .param("price", trip.seatPrice()).param("fare", trip.seatPrice().multiply(BigDecimal.valueOf(in.passengers().size())))
                .param("fee", number("CS_PASSENGER_FEE", trip.ownerId(), "amount")).param("pickup", in.pickupStopId()).param("dropoff", in.dropoffStopId())
                .param("commission", pricing.commission(trip.ownerId(), PRODUCT).ruleId())
                .param("cancellation", pricing.cancellation(trip.ownerId(), PRODUCT).ruleId())
                .param("until", time(until.isBefore(trip.departsAt()) ? until : trip.departsAt()))
                .param("minutes", number("CS_SEAT_HOLD", trip.ownerId(), "minutes").intValue()).query(UUID.class).single();
        history.record(StatusHistory.Kind.CAR_BOOKING, id, null, Status.PENDING_PAYMENT.name(), user, null);
        return id;
    }

    /** Gives the booking all seats of its passengers, or says that one of them belongs to somebody else. */
    private boolean take(UUID bookingId, UUID tripId) {
        var taken = jdbc.sql("""
                UPDATE cs_trip_seats s SET booking_id = :booking
                WHERE s.trip_id = :trip AND NOT s.blocked AND s.seat_no IN (SELECT seat_no FROM cs_booking_passengers WHERE booking_id = :booking)
                  AND (s.booking_id IS NULL OR s.booking_id = :booking OR NOT EXISTS (SELECT 1 FROM cs_bookings b WHERE b.id = s.booking_id AND cs_keeps_seats(b)))
                """).param("booking", bookingId).param("trip", tripId).update();
        return taken == jdbc.sql("SELECT seat_count::int FROM cs_bookings WHERE id = ?").param(bookingId).query(Integer.class).single();
    }

    /** One user after the other, so that the limit holds for requests at the same moment. */
    private void mayHoldMore(UUID user) {
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(user).query(Integer.class).single();
        var unpaid = jdbc.sql("SELECT count(*) FROM cs_bookings WHERE passenger_id = ? AND status = 'PENDING_PAYMENT' AND hold_expires_at > now()").param(user)
                .query(Integer.class).single();
        if (unpaid >= MOST_UNPAID) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_UNPAID", "Pay or cancel your other bookings first.");
        }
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
     * Gives up seats. What comes back for paid ones follows the terms they were booked under.
     *
     * @param expected the refund that the passenger was shown. The free time may have ended since then
     */
    View cancel(UUID id, BigDecimal expected) {
        var row = lockWithTrip(own(id));
        if (row.status() == Status.CONFIRMED) {
            var trip = trips.find(row.tripId()).orElseThrow();
            var terms = cancellation(row, trip);
            if (terms == null) {
                throw new ApiException(HttpStatus.CONFLICT, "TOO_LATE_TO_CANCEL", "This trip has already left, so it cannot be cancelled.");
            }
            if (expected == null || expected.compareTo(terms.refund()) != 0) {
                throw new ApiException(HttpStatus.CONFLICT, "REFUND_CHANGED", "The refund is LKR " + terms.refund() + " now.");
            }
            var percent = percentBack(row, trip);
            endPaid(row, trip, part(row.fareAmount(), percent), part(row.passengerFee(), percent), CarRefunds.Reason.PASSENGER_CANCELLED, CarBookingCancelled.By.PASSENGER);
            return get(id);
        }
        if (row.status() != Status.PENDING_PAYMENT) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        end(row, Status.CANCELLED, CurrentUser.id(), null);
        return get(id);
    }

    /**
     * What comes back if the team cancels this booking now, or nothing when it cannot be cancelled any more.
     *
     * @param percent instead of the terms of the booking, or null
     */
    @Transactional(readOnly = true)
    Optional<CarBookingDesk.Back> teamRefund(UUID id, BigDecimal percent) {
        var row = find(id, "").orElseThrow(CarBookings::notFound);
        return row.status() == Status.PENDING_PAYMENT ? Optional.of(new CarBookingDesk.Back(BigDecimal.ZERO, BigDecimal.ZERO))
                : teamRefund(row, trips.find(row.tripId()).orElseThrow(), percent);
    }

    private Optional<CarBookingDesk.Back> teamRefund(Row row, Trip trip, BigDecimal percent) {
        if (cancellation(row, trip) == null) {
            return Optional.empty();
        }
        var used = percent == null ? percentBack(row, trip) : percent;
        return Optional.of(new CarBookingDesk.Back(used, part(row.fareAmount(), used).add(part(row.passengerFee(), used))));
    }

    /** @param expected the refund that the admin has confirmed. It may have become less since then */
    void cancelByTeam(UUID id, BigDecimal percent, BigDecimal expected) {
        var row = lockWithTrip(find(id, "").orElseThrow(CarBookings::notFound));
        if (row.status() == Status.PENDING_PAYMENT) {
            end(row, Status.CANCELLED, CurrentUser.id(), "The team cancelled the booking");
            return;
        }
        if (row.status() != Status.CONFIRMED) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_STATUS_WRONG", "This booking has already ended.");
        }
        var trip = trips.find(row.tripId()).orElseThrow();
        var back = teamRefund(row, trip, percent)
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "TOO_LATE_TO_CANCEL", "This trip has already left, so it cannot be cancelled."));
        if (expected == null || expected.compareTo(back.refund()) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "REFUND_CHANGED", "The refund is LKR " + back.refund() + " now.");
        }
        endPaid(row, trip, part(row.fareAmount(), back.percent()), part(row.passengerFee(), back.percent()), CarRefunds.Reason.TEAM_CANCELLED,
                CarBookingCancelled.By.TEAM_ONE_BOOKING);
    }

    /** The owner or the team takes the trip away, so everybody gets everything back. The caller has locked the trip. */
    @Transactional(propagation = Propagation.MANDATORY)
    void endAll(Trip trip, CarBookingCancelled.By by) {
        var open = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('PENDING_PAYMENT','CONFIRMED') ORDER BY b.id FOR UPDATE OF b").param(trip.id())
                .query(Row.class).list();
        for (var row : open) {
            if (row.status() == Status.CONFIRMED) {
                endPaid(row, trip, row.fareAmount(), row.passengerFee(), CarRefunds.Reason.TRIP_CANCELLED, by);
            } else {
                end(row, Status.CANCELLED, CurrentUser.id(), by == CarBookingCancelled.By.TEAM ? "The team cancelled the trip" : "The owner cancelled the trip");
            }
        }
    }

    /** The caller has locked the trip and starts it. */
    @Transactional(propagation = Propagation.MANDATORY)
    void started(Trip trip) {
        for (var row : ofTrip(trip, Status.PENDING_PAYMENT)) {
            end(row, Status.CANCELLED, null, "The trip has started");
        }
        tell(trip, ofTrip(trip, Status.CONFIRMED), false);
    }

    /** The caller has locked and finished the trip. A passenger who did not come gets nothing back, as after the departure. */
    @Transactional(propagation = Propagation.MANDATORY)
    void finished(Trip trip, Set<UUID> absent) {
        var open = ofTrip(trip, Status.CONFIRMED);
        var here = tickets(open.stream().map(Row::id).toList()).values().stream().filter(ticket -> ticket.status() == TicketStatus.BOARDED)
                .map(Ticket::bookingId).collect(Collectors.toSet());
        if (!open.stream().map(Row::id).collect(Collectors.toSet()).containsAll(absent) || absent.stream().anyMatch(here::contains)) {
            throw new ApiException(HttpStatus.CONFLICT, "PASSENGERS_CHANGED", "Somebody on this list has got on, or does not travel on this trip.");
        }
        for (var row : open) {
            var to = absent.contains(row.id()) ? Status.NO_SHOW : Status.COMPLETED;
            jdbc.sql("UPDATE cs_bookings SET status = ? WHERE id = ?").params(to.name(), row.id()).update();
            history.record(StatusHistory.Kind.CAR_BOOKING, row.id(), row.status().name(), to.name(), CurrentUser.id(), null);
        }
        tell(trip, open.stream().filter(row -> !absent.contains(row.id())).toList(), true);
    }

    private List<Row> ofTrip(Trip trip, Status status) {
        return jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status = ? ORDER BY b.id FOR UPDATE OF b").params(trip.id(), status.name()).query(Row.class).list();
    }

    private void tell(Trip trip, List<Row> rows, boolean arrived) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        var car = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber();
        rows.forEach(row -> events.publishEvent(new CarTripMoved(
                row.reference(), row.passengerId(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(), car, arrived)));
    }

    /** @param code the text of the QR code */
    List<TripPassenger> checkTicket(UUID tripId, String code) {
        var trip = boarding(tripId);
        var booking = jdbc.sql("SELECT k.booking_id FROM cs_tickets k JOIN cs_bookings b ON b.id = k.booking_id WHERE k.token_hash = ? AND b.trip_id = ?")
                .params(secrets.fingerprint(code.strip()), trip.id()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TICKET_WRONG", "This is not a ticket for this trip."));
        return board(trip, booking);
    }

    /** For a passenger whose phone is off. The owner knows them by name. */
    List<TripPassenger> board(UUID tripId, UUID bookingId) {
        return board(boarding(tripId), bookingId);
    }

    private List<TripPassenger> board(Trip trip, UUID bookingId) {
        var row = find(bookingId, " FOR UPDATE OF b").filter(found -> found.tripId().equals(trip.id())).orElseThrow(CarBookings::notFound);
        var ticket = tickets(List.of(row.id())).get(row.id());
        if (row.status() != Status.CONFIRMED || ticket == null || ticket.status() == TicketStatus.CANCELLED) {
            throw new ApiException(HttpStatus.CONFLICT, "TICKET_CANCELLED", "This booking was cancelled.");
        }
        if (ticket.status() == TicketStatus.BOARDED) {
            throw new ApiException(HttpStatus.CONFLICT, "TICKET_USED", "This ticket has already been checked.");
        }
        jdbc.sql("UPDATE cs_tickets SET status = 'BOARDED', boarded_at = now() WHERE id = ?").param(ticket.id()).update();
        return ofBooking(trip, bookingId);
    }

    /** Takes back a boarding by mistake, until the trip is finished. */
    List<TripPassenger> unboard(UUID tripId, UUID bookingId) {
        var trip = boarding(tripId);
        find(bookingId, " FOR UPDATE OF b").filter(found -> found.tripId().equals(trip.id())).orElseThrow(CarBookings::notFound);
        jdbc.sql("UPDATE cs_tickets SET status = 'ISSUED', boarded_at = NULL WHERE booking_id = ? AND status = 'BOARDED'").param(bookingId).update();
        return ofBooking(trip, bookingId);
    }

    private List<TripPassenger> ofBooking(Trip trip, UUID bookingId) {
        return passengers(trip.id()).stream().filter(person -> person.bookingId().equals(bookingId)).toList();
    }

    private Trip boarding(UUID tripId) {
        var owner = owners.currentForChange();
        var trip = trips.lock(tripId).filter(found -> found.ownerId().equals(owner.id()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
        if (!boards(trip)) {
            throw new ApiException(HttpStatus.CONFLICT, "BOARDING_CLOSED", "Tickets can be checked from one hour before departure until the trip is finished.");
        }
        return trip;
    }

    private static boolean boards(Trip trip) {
        return trip.status() == CarTripDto.Status.IN_PROGRESS || trip.status() == CarTripDto.Status.PUBLISHED && !Instant.now().isBefore(CarTrips.startsFrom(trip));
    }

    private Map<UUID, Ticket> tickets(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql("SELECT id, booking_id, status FROM cs_tickets WHERE booking_id IN (:ids)").param("ids", bookings)
                .query(Ticket.class).list().stream().collect(Collectors.toMap(Ticket::bookingId, ticket -> ticket));
    }

    private static Presence presence(Status booking, Ticket ticket) {
        return switch (booking) {
            case COMPLETED -> Presence.TRAVELLED;
            case NO_SHOW -> Presence.ABSENT;
            default -> ticket != null && ticket.status() == TicketStatus.BOARDED ? Presence.ON_BOARD : Presence.EXPECTED;
        };
    }

    private void endPaid(Row row, Trip trip, BigDecimal fareBack, BigDecimal feeBack, CarRefunds.Reason reason, CarBookingCancelled.By by) {
        end(row, Status.CANCELLED, CurrentUser.id(), reason.name());
        jdbc.sql("UPDATE cs_tickets SET status = 'CANCELLED' WHERE booking_id = ?").param(row.id()).update();
        var back = fareBack.add(feeBack);
        if (back.signum() > 0) {
            money.refunded(money(row, trip), refunds.send(row.id(), back, reason), fareBack, feeBack);
        }
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new CarBookingCancelled(
                row.reference(), row.passengerId(), owners.find(trip.ownerId()).orElseThrow().userId(), names.get(trip.originId()).name(),
                names.get(trip.destinationId()).name(), trip.departsAt(), seats(row.id()), back, by));
    }

    /** What the passenger gets back now, or null when the booking cannot be cancelled any more. */
    private Cancellation cancellation(Row row, Trip trip) {
        if (row.status() != Status.CONFIRMED || trip.status() != CarTripDto.Status.PUBLISHED || !trip.departsAt().isAfter(Instant.now())) {
            return null;
        }
        var percent = percentBack(row, trip);
        var refund = part(row.fareAmount(), percent).add(part(row.passengerFee(), percent));
        return new Cancellation(refund, row.total().subtract(refund), freeUntil(row, trip));
    }

    private BigDecimal percentBack(Row row, Trip trip) {
        return Instant.now().isAfter(freeUntil(row, trip)) ? pricing.cancellation(row.cancellationRuleId()).lateRefundPercent() : BigDecimal.valueOf(100);
    }

    private Instant freeUntil(Row row, Trip trip) {
        return trip.departsAt().minus(Duration.ofHours(pricing.cancellation(row.cancellationRuleId()).freeUntilHours()));
    }

    private static BigDecimal part(BigDecimal amount, BigDecimal percent) {
        return amount.multiply(percent).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    private static CarMoney.Booking money(Row row, Trip trip) {
        return new CarMoney.Booking(row.id(), trip.ownerId(), row.commissionRuleId(), row.fareAmount(), row.passengerFee());
    }

    private String seats(UUID bookingId) {
        return people(List.of(bookingId)).get(bookingId).stream().map(Person::label).collect(Collectors.joining(", "));
    }

    /** The numbers of a trip of the owner who is logged in. */
    @Transactional(readOnly = true)
    PassengerSummary summary(UUID tripId) {
        ownTrip(tripId);
        return releases.summary(PassengerReleases.Service.CAR_SHARING, tripId, releases.shown(PassengerReleases.Service.CAR_SHARING, tripId));
    }

    private Trip ownTrip(UUID tripId) {
        var owner = owners.current();
        return trips.find(tripId).filter(found -> found.ownerId().equals(owner.id()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
    }

    /**
     * Who has paid for a seat on a trip of the owner who is logged in. Before the details are released there is nobody here,
     * and from the time when people get on only the seats and booking numbers, which the owner needs for that.
     */
    @Transactional(readOnly = true)
    List<TripPassenger> passengers(UUID tripId) {
        var trip = ownTrip(tripId);
        var shown = releases.shown(PassengerReleases.Service.CAR_SHARING, tripId);
        if (!shown && trip.status() != CarTripDto.Status.COMPLETED && !boards(trip)) {
            return List.of();
        }
        var rows = jdbc.sql(SELECT + "WHERE b.trip_id = ? AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW')").param(tripId).query(Row.class).list().stream()
                .collect(Collectors.toMap(Row::id, row -> row));
        var stops = trips.stops(List.of(tripId)).get(tripId);
        var tickets = tickets(rows.keySet());
        return people(rows.keySet()).values().stream().flatMap(List::stream).sorted(java.util.Comparator.comparingInt(Person::seatNo)).map(person -> {
            var row = rows.get(person.bookingId());
            return new TripPassenger(
                    row.id(), row.reference(), person.label(), shown ? person.fullName() : null, shown && underWay(trip) ? person.phone() : null,
                    shown ? stop(stops, row.pickupStopId()) : null, shown ? stop(stops, row.dropoffStopId()) : null, row.seatPrice(), presence(row.status(), tickets.get(row.id())));
        }).toList();
    }

    // ---- for payments

    @Override
    public BigDecimal due(UUID bookingId) {
        var row = lock(own(bookingId).id());
        if (!row.held()) {
            throw new ApiException(HttpStatus.CONFLICT, "BOOKING_NOT_PAYABLE", "The seats are no longer held for this booking.");
        }
        return row.total();
    }

    /** Also when the money comes after the hold has run out, as long as the seats are free. */
    @Override
    public Confirmation confirm(UUID bookingId) {
        var row = lockWithTrip(find(bookingId, "").orElseThrow());
        var trip = trips.find(row.tripId()).orElseThrow();
        if (row.paid()) {
            return Confirmation.ALREADY_CONFIRMED;
        }
        if (row.status() == Status.CANCELLED || trip.status() != CarTripDto.Status.PUBLISHED || !trip.departsAt().isAfter(Instant.now())
                || !allFree(bookingId, trip.id())) {
            return Confirmation.NOT_POSSIBLE;
        }
        take(bookingId, trip.id());
        jdbc.sql("UPDATE cs_bookings SET status = 'CONFIRMED', confirmed_at = now() WHERE id = ?").param(bookingId).update();
        history.record(StatusHistory.Kind.CAR_BOOKING, bookingId, row.status().name(), Status.CONFIRMED.name(), null, "Paid");
        money.paid(money(row, trip));
        var ticket = UUID.randomUUID();
        jdbc.sql("INSERT INTO cs_tickets (id, booking_id, token_hash) VALUES (?, ?, ?)").params(ticket, bookingId, secrets.fingerprint(token(ticket))).update();
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new CarBookingConfirmed(
                row.reference(), row.passengerId(), owners.find(trip.ownerId()).orElseThrow().userId(), names.get(trip.originId()).name(),
                names.get(trip.destinationId()).name(), trip.departsAt(), stop(trips.stops(List.of(trip.id())).get(trip.id()), row.pickupStopId()).at(),
                vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber(),
                seats(bookingId)));
        return Confirmation.CONFIRMED;
    }

    private boolean allFree(UUID bookingId, UUID tripId) {
        return jdbc.sql("""
                SELECT NOT EXISTS (
                  SELECT 1 FROM cs_booking_passengers p LEFT JOIN cs_trip_seats s ON s.trip_id = :trip AND s.seat_no = p.seat_no
                  LEFT JOIN cs_bookings b ON b.id = s.booking_id AND b.id <> :booking
                  WHERE p.booking_id = :booking AND (s.seat_no IS NULL OR s.blocked OR coalesce(cs_keeps_seats(b), false)))
                """).param("trip", tripId).param("booking", bookingId).query(Boolean.class).single();
    }

    @Override
    @Transactional(readOnly = true)
    public boolean isOwn(UUID bookingId) {
        return find(bookingId, "").filter(row -> row.passengerId().equals(CurrentUser.id())).isPresent();
    }

    /** Ends bookings that nobody paid in time. The seats were free from that moment already. */
    @Scheduled(fixedDelay = 60_000, initialDelay = 75_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void expire() {
        for (var id : jdbc.sql("SELECT id FROM cs_bookings WHERE status = 'PENDING_PAYMENT' AND hold_expires_at <= now() LIMIT 500").query(UUID.class).list()) {
            transaction.executeWithoutResult(state -> {
                var row = lockWithTrip(find(id, "").orElseThrow());
                if (row.status() == Status.PENDING_PAYMENT) {
                    end(row, Status.EXPIRED, null, "Not paid in time");
                }
            });
        }
    }

    private void end(Row row, Status to, UUID actor, String reason) {
        jdbc.sql("UPDATE cs_bookings SET status = :to, cancelled_at = CASE WHEN :to = 'CANCELLED' THEN now() END WHERE id = :id").param("to", to.name())
                .param("id", row.id()).update();
        jdbc.sql("UPDATE cs_trip_seats SET booking_id = NULL WHERE booking_id = ?").param(row.id()).update();
        history.record(StatusHistory.Kind.CAR_BOOKING, row.id(), row.status().name(), to.name(), actor, reason);
    }

    // ---- reading

    private Optional<Row> find(UUID id, String lock) {
        return jdbc.sql(SELECT + "WHERE b.id = ?" + lock).param(id).query(Row.class).optional();
    }

    private Row lock(UUID id) {
        return find(id, " FOR UPDATE OF b").orElseThrow(CarBookings::notFound);
    }

    private Row lockWithTrip(Row row) {
        trips.lock(row.tripId());
        return lock(row.id());
    }

    private Row own(UUID id) {
        return find(id, "").filter(row -> row.passengerId().equals(CurrentUser.id())).orElseThrow(CarBookings::notFound);
    }

    private Map<UUID, List<Person>> people(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT p.booking_id, p.seat_no, s.label, p.full_name, p.phone FROM cs_booking_passengers p JOIN cs_bookings b ON b.id = p.booking_id
                JOIN cs_trip_seats s ON s.trip_id = b.trip_id AND s.seat_no = p.seat_no WHERE p.booking_id IN (:ids) ORDER BY p.seat_no
                """).param("ids", bookings).query(Person.class).list().stream().collect(Collectors.groupingBy(Person::bookingId));
    }

    private List<View> views(List<Row> rows) {
        if (rows.isEmpty()) {
            return List.of();
        }
        var ids = rows.stream().map(Row::id).toList();
        var people = people(ids);
        var tickets = tickets(ids).values().stream().collect(Collectors.toMap(Ticket::bookingId, ticket -> new TicketView(token(ticket.id()), ticket.status())));
        var tripIds = rows.stream().map(Row::tripId).collect(Collectors.toSet());
        var found = trips.byId(tripIds);
        var stops = trips.stops(tripIds);
        var cars = vehicles.byId(found.values().stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var hosts = drivers.byId(found.values().stream().map(Trip::driverId).collect(Collectors.toSet()));
        var names = places.byId(found.values().stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        var toRate = reviews.toRate(ids);
        return rows.stream().map(row -> {
            var trip = found.get(row.tripId());
            var car = cars.get(trip.vehicleId());
            var host = hosts.get(trip.driverId());
            var terms = pricing.cancellation(row.cancellationRuleId());
            return new View(
                    row.id(), row.reference(), row.status(), trip.id(), car.title(), row.paid() ? car.registrationNumber() : null,
                    CarTripSearch.shortName(host.fullName()), row.paid() && underWay(trip) ? host.phone() : null, names.get(trip.originId()).name(),
                    names.get(trip.destinationId()).name(), trip.departsAt(), trip.arrivesAt(), stop(stops.get(trip.id()), row.pickupStopId()),
                    stop(stops.get(trip.id()), row.dropoffStopId()),
                    people.get(row.id()).stream().map(p -> new PassengerView(p.seatNo(), p.label(), p.fullName(), p.phone())).toList(), row.seatPrice(),
                    row.fareAmount(), row.passengerFee(), row.total(), row.status() == Status.PENDING_PAYMENT ? row.holdExpiresAt() : null,
                    terms.freeUntilHours(), terms.lateRefundPercent(), tickets.get(row.id()), cancellation(row, trip), row.createdAt(), toRate.get(row.id()));
        }).toList();
    }

    /** Before and during the trip. After it, nobody sees the phone number of the other any more. */
    static boolean underWay(Trip trip) {
        return (trip.status() == CarTripDto.Status.PUBLISHED || trip.status() == CarTripDto.Status.IN_PROGRESS)
                && trip.arrivesAt().plus(AFTER_ARRIVAL).isAfter(Instant.now());
    }

    private static StopView stop(List<CarTripDto.StopView> stops, UUID id) {
        return stops.stream().filter(stop -> stop.id().equals(id)).findFirst().map(stop -> new StopView(stop.id(), stop.place(), stop.at())).orElseThrow();
    }

    /** What the QR code says. It can be made again only with the key of the server, so it need not be stored. */
    private String token(UUID ticketId) {
        return "C1." + secrets.fingerprint("car-ticket:" + ticketId);
    }

    // ---- checks

    private static void checkStops(List<CarTripDto.StopView> stops, UUID pickup, UUID dropoff) {
        var ids = stops.stream().map(CarTripDto.StopView::id).toList();
        var on = ids.indexOf(pickup);
        var off = ids.indexOf(dropoff);
        if (on < 0 || off <= on || !stops.get(on).pickup() || !stops.get(off).dropoff()) {
            throw invalid("STOPS_WRONG", "Choose a pickup and a later drop-off of this trip.");
        }
    }

    private BigDecimal number(String rule, UUID ownerId, String field) {
        return new BigDecimal(String.valueOf(rules.current(rule, ownerId, PRODUCT).value().get(field)));
    }

    private String reference() {
        return "CS-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
    }

    private static ApiException notOnSale() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_ON_SALE", "This trip cannot be booked any more.");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
