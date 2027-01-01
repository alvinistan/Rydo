package app.marketplace.bookings;

import app.marketplace.bookings.TransferDto.Answer;
import app.marketplace.bookings.TransferDto.Money;
import app.marketplace.bookings.TransferDto.Moved;
import app.marketplace.bookings.TransferDto.OtherTrip;
import app.marketplace.bookings.TransferDto.Plan;
import app.marketplace.bookings.TransferDto.Problem;
import app.marketplace.bookings.TransferDto.Target;
import app.marketplace.bookings.TransferDto.ToMove;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.inventory.Seats;
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.releases.PassengerReleases;
import app.marketplace.trips.TripMoves;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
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
 * Moves the passengers of a trip with few bookings to another trip on the same route and day. The price, the payment and the reference of
 * a booking stay the same. A move takes effect at once, and then the passenger may accept, choose another trip or refuse.
 */
@Service
@Transactional
class Transfers {

    private static final String FEW = "Few bookings";

    private enum By { OWNER, ADMIN, CUSTOMER }

    private record Seated(
            UUID id, String reference, UUID passengerId, UUID originalTripId, UUID pickupStopId, UUID dropoffStopId, BigDecimal fareAmount, UUID commissionRuleId,
            int seats, int women, String fullName) {}

    private record Person(UUID bookingId, UUID passengerId, boolean woman, BigDecimal seatFare, String label) {}

    private record Late(UUID moveId, UUID bookingId) {}

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final Moves moves;
    private final TripSales trips;
    private final TripMoves tripMoves;
    private final Seats seats;
    private final Pricing pricing;
    private final BusinessRules rules;
    private final Owners owners;
    private final PassengerReleases releases;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;
    private final boolean enabled;

    Transfers(
            JdbcClient jdbc, Bookings bookings, Moves moves, TripSales trips, TripMoves tripMoves, Seats seats, Pricing pricing, BusinessRules rules, Owners owners, PassengerReleases releases,
            AuditRecorder audit, ApplicationEventPublisher events, PlatformTransactionManager transactions, @Value("${marketplace.transfers.enabled}") boolean enabled) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.moves = moves;
        this.trips = trips;
        this.tripMoves = tripMoves;
        this.seats = seats;
        this.pricing = pricing;
        this.rules = rules;
        this.owners = owners;
        this.releases = releases;
        this.audit = audit;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
        this.enabled = enabled;
    }

    // ---- for the company and for admins

    @Transactional(readOnly = true)
    Plan ofCompany(UUID tripId) {
        return plan(own(tripId), false);
    }

    @Transactional(readOnly = true)
    Plan ofAdmin(UUID tripId) {
        return plan(trip(tripId), true);
    }

    /** Trips that still can be changed, the one with the fewest passengers first. */
    @Transactional(readOnly = true)
    List<Plan> suggestions() {
        return tripMoves.withFewPassengers().stream().map(id -> plan(trip(id), true)).filter(plan -> plan.problem() == null || plan.problem() == Problem.OFF).toList();
    }

    Plan moveByCompany(UUID tripId, UUID toTripId) {
        own(tripId);
        moveAll(tripId, toTripId, By.OWNER);
        return ofCompany(tripId);
    }

    Plan moveByAdmin(UUID tripId, UUID toTripId) {
        trip(tripId);
        moveAll(tripId, toTripId, By.ADMIN);
        return ofAdmin(tripId);
    }

    private Plan plan(TripSales.Summary trip, boolean forAdmin) {
        var people = seated(trip.id());
        var firstOwners = firstOwners(people);
        var sold = people.stream().mapToInt(Seated::seats).sum();
        var deadline = rules.current("TRANSFER_DEADLINE", trip.ownerId(), trip.product());
        var hours = new BigDecimal(deadline.value().get("hoursBeforeDeparture").toString());
        var difference = rules.find("TRANSFER_DIFFERENCE", trip.ownerId(), trip.product());
        var now = Instant.now();
        var candidates = trip.product().equals("PRIVATE_HIRE") ? List.<TripMoves.Target>of() : tripMoves.targets(trip.id());
        var travellers = travellers(people, trip.id());
        var targets = candidates.stream().filter(target -> !people.isEmpty() && now.isBefore(Moves.before(earlier(trip.departsAt(), target.departsAt()), hours))).map(target -> {
            var free = free(target.tripId());
            var fits = fits(people, free);
            var money = people.stream().map(person -> money(person, target, firstOwners.get(person.id()), difference.orElse(null))).toList();
            return new Target(
                    target.tripId(), target.company(), target.vehicle(), target.departsAt(), target.arrivesAt(), target.seats(), target.freeSeats(), fits,
                    fits ? people.stream().map(person -> labels(choose(travellers.get(person.id()), free))).toList() : List.of(),
                    target.ownerId().equals(trip.ownerId()) ? sum(money.stream().map(Money::receives).toList()) : BigDecimal.ZERO, forAdmin ? total(money) : null);
        }).toList();
        Problem problem = null;
        if (!enabled) {
            problem = Problem.OFF;
        } else if (!trip.status().equals("PUBLISHED") || trip.product().equals("PRIVATE_HIRE")) {
            problem = Problem.NOT_ON_SALE;
        } else if (people.isEmpty()) {
            problem = Problem.NO_PASSENGERS;
        } else if (!now.isBefore(Moves.before(trip.departsAt(), hours))) {
            problem = Problem.TOO_LATE;
        } else if (targets.stream().noneMatch(Target::possible)) {
            problem = Problem.NO_TRIP;
        }
        var shown = forAdmin || releases.shown(PassengerReleases.Service.VAN, trip.id());
        var count = seats.counts(List.of(trip.id())).get(trip.id());
        return new Plan(
                trip.id(), trip.company(), trip.vehicle(), trip.from(), trip.to(), trip.departsAt(), count == null ? 0 : count.total(), sold,
                people.stream().map(person -> new ToMove(
                        shown ? person.reference() : null, shown ? person.fullName() : null, person.seats(), travellers.get(person.id()).stream().map(Person::label).collect(Collectors.joining(", ")))).toList(), problem,
                Moves.before(trip.departsAt(), hours), sum(people.stream().map(this::rest).toList()),
                Moves.terms(rules.current("TRANSFER_REFUSAL", trip.ownerId(), trip.product())), targets, moved(trip, forAdmin, shown));
    }

    /** Who was moved away from this trip and what they said. They no longer travel with this company, so it does not see names. */
    private List<Moved> moved(TripSales.Summary trip, boolean forAdmin, boolean shown) {
        var rows = moves.from(trip.id());
        if (rows.isEmpty()) {
            return List.of();
        }
        var found = trips.summaries(rows.stream().flatMap(row -> Stream.of(row.toTripId(), row.nowOnTripId())).collect(Collectors.toSet()));
        var seatsHad = moves.seats(rows.stream().map(Moves.Row::bookingId).toList());
        var people = jdbc.sql(SEATED + "WHERE b.id IN (:ids)").param("ids", rows.stream().map(Moves.Row::bookingId).toList()).query(Seated.class).list().stream()
                .collect(Collectors.toMap(Seated::id, person -> person));
        return rows.stream().map(row -> {
            var until = Moves.answerBy(moves.terms(row.refusalRuleId()), found.get(row.toTripId()).departsAt());
            var now = found.get(row.nowOnTripId());
            var person = people.get(row.bookingId());
            var rest = row.providerAmount().add(row.differenceAmount());
            return new Moved(
                    shown ? person.reference() : null, forAdmin ? person.fullName() : null, row.seatCount(), seatsOf(seatsHad, row.bookingId(), row.fromTripId(), true), now.company(), now.departsAt(),
                    seatsOf(seatsHad, row.bookingId(), row.nowOnTripId(), false), row.createdAt(), Moves.answer(row, until), until,
                    !forAdmin || row.bookingStatus().equals("CANCELLED") ? null : new Money(row.customerAmount(), row.customerAmount().subtract(rest), row.providerAmount(), row.differenceAmount(),
                            toPlatform(row.differenceAmount(), row.differenceRuleId() == null ? null : rules.byId(row.differenceRuleId()))));
        }).toList();
    }

    private void moveAll(UUID tripId, UUID toTripId, By by) {
        mustBeOn();
        tripMoves.lock(tripId, toTripId);
        var trip = trip(tripId);
        var people = seated(tripId);
        if (!trip.status().equals("PUBLISHED") || people.isEmpty()) {
            throw conflict("NO_PASSENGERS", "This trip has no passengers to move.");
        }
        var target = tripMoves.targets(tripId).stream().filter(other -> other.tripId().equals(toTripId)).findFirst()
                .orElseThrow(() -> conflict("TRIP_NOT_POSSIBLE", "Passengers cannot be moved to this trip, or not any more."));
        var rule = rules.current("TRANSFER_DEADLINE", trip.ownerId(), trip.product());
        if (!Instant.now().isBefore(Moves.before(earlier(trip.departsAt(), target.departsAt()), new BigDecimal(rule.value().get("hoursBeforeDeparture").toString())))) {
            throw conflict("TOO_LATE", "It is too late to move passengers of this trip.");
        }
        if (!fits(people, free(toTripId))) {
            throw conflict("NOT_ENOUGH_SEATS", "The other trip does not have enough free seats any more.");
        }
        var transfer = decide(trip, toTripId, by);
        var firstOwners = firstOwners(people);
        for (var person : people) {
            move(transfer, trip, target, person, firstOwners.get(person.id()), by);
        }
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), by.name(), "TRIP_PASSENGERS_MOVED", "TRIP", tripId, null, Map.of("toTrip", toTripId.toString(), "bookings", people.size())));
        // Somebody may be paying for a seat at this moment. Then the trip stays on sale.
        if (seats.counts(List.of(tripId)).get(tripId).untouched()) {
            tripMoves.closeEmpty(tripId, "All passengers were moved to another trip");
        }
    }

    private UUID decide(TripSales.Summary trip, UUID toTripId, By by) {
        return jdbc.sql("""
                INSERT INTO trip_transfers (from_trip_id, to_trip_id, requested_by, requested_as, reason, deadline_rule_id, refusal_rule_id, difference_rule_id)
                VALUES (:from, :to, :by, :as, :reason, :deadline, :refusal, :difference) RETURNING id
                """).param("from", trip.id()).param("to", toTripId).param("by", CurrentUser.id()).param("as", by.name())
                .param("reason", by == By.CUSTOMER ? "Chosen by the passenger" : FEW)
                .param("deadline", rules.current("TRANSFER_DEADLINE", trip.ownerId(), trip.product()).id())
                .param("refusal", rules.current("TRANSFER_REFUSAL", trip.ownerId(), trip.product()).id())
                .param("difference", rules.find("TRANSFER_DIFFERENCE", trip.ownerId(), trip.product()).map(BusinessRules.Rule::id).orElse(null), Types.OTHER)
                .query(UUID.class).single();
    }

    /** The old seats are freed, new ones are sold and the tickets are replaced, all in one transaction. */
    private UUID move(UUID transfer, TripSales.Summary from, TripMoves.Target to, Seated booking, UUID firstOwner, By by) {
        var money = money(booking, to, firstOwner, null);
        var id = jdbc.sql("""
                INSERT INTO booking_transfers (transfer_id, booking_id, from_trip_id, to_trip_id, seat_count, customer_amount, receiver_list_amount, provider_amount,
                  difference_amount) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING id
                """).params(transfer, booking.id(), from.id(), to.tripId(), booking.seats(), booking.fareAmount(), listPrice(booking, to), money.receives(), money.difference())
                .query(UUID.class).single();
        var people = travellers(List.of(booking), from.id()).get(booking.id());
        giveBack(booking.id(), from.id());
        var stops = tripMoves.sameStops(booking.pickupStopId(), booking.dropoffStopId(), to.tripId());
        jdbc.sql("UPDATE bookings SET trip_id = ?, pickup_stop_id = ?, dropoff_stop_id = ?, updated_at = now() WHERE id = ?")
                .params(to.tripId(), stops.pickup(), stops.dropoff(), booking.id()).update();
        var chosen = choose(people, free(to.tripId()));
        if (!seats.sell(to.tripId(), booking.id(), chosen.stream().map(Seats.Seat::seatNo).collect(Collectors.toSet()))) {
            throw conflict("NOT_ENOUGH_SEATS", "The other trip does not have enough free seats any more.");
        }
        var travellers = new ArrayList<BookingConfirmed.Traveller>();
        for (int i = 0; i < people.size(); i++) {
            var seat = chosen.get(i);
            jdbc.sql("""
                    INSERT INTO booking_seats (booking_id, trip_id, seat_no, passenger_id, seat_fare) VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT (booking_id, trip_id, seat_no) DO UPDATE SET passenger_id = EXCLUDED.passenger_id, released_at = NULL
                    """).params(booking.id(), to.tripId(), seat.seatNo(), people.get(i).passengerId(), people.get(i).seatFare()).update();
            travellers.add(new BookingConfirmed.Traveller(people.get(i).passengerId(), seat.seatNo(), seat.label()));
        }
        var trip = trip(to.tripId());
        var pickupAt = trip.stops().stream().filter(stop -> stop.id().equals(stops.pickup())).findFirst().orElseThrow().at();
        var answerBy = by == By.CUSTOMER ? null : Moves.answerBy(Moves.terms(rules.current("TRANSFER_REFUSAL", from.ownerId(), from.product())), to.departsAt());
        events.publishEvent(new BookingMoved(booking.id(), booking.reference(), booking.passengerId(), trip, pickupAt, travellers, answerBy,
                new BookingMoved.Money(id, from.ownerId(), money.receives(), money.difference(), booking.commissionRuleId())));
        return id;
    }

    private void giveBack(UUID bookingId, UUID tripId) {
        seats.giveBack(tripId, bookingId);
        jdbc.sql("UPDATE booking_seats SET released_at = now() WHERE booking_id = ? AND trip_id = ? AND released_at IS NULL").params(bookingId, tripId).update();
    }

    private List<Seats.Seat> free(UUID tripId) {
        return new ArrayList<>(seats.ofTrip(tripId).stream().filter(seat -> seat.state().equals("AVAILABLE")).toList());
    }

    /** Takes one free seat for each person. Women get the seats that are kept for them first, and nobody else gets those. */
    private static List<Seats.Seat> choose(List<Person> people, List<Seats.Seat> free) {
        return people.stream().map(person -> {
            var seat = (person.woman() ? free.stream().filter(Seats.Seat::ladies).findFirst() : Optional.<Seats.Seat>empty())
                    .or(() -> free.stream().filter(other -> !other.ladies()).findFirst())
                    .orElseThrow(() -> conflict("NOT_ENOUGH_SEATS", "The other trip does not have enough free seats any more."));
            free.remove(seat);
            return seat;
        }).toList();
    }

    private static String labels(List<Seats.Seat> chosen) {
        return chosen.stream().map(Seats.Seat::label).collect(Collectors.joining(", "));
    }

    private static String seatsOf(List<Moves.Seat> all, UUID booking, UUID trip, boolean also) {
        return all.stream().filter(seat -> seat.bookingId().equals(booking) && seat.tripId().equals(trip) && (also || !seat.released())).map(Moves.Seat::label)
                .collect(Collectors.joining(", "));
    }

    private static boolean fits(List<Seated> people, List<Seats.Seat> free) {
        var ladies = (int) free.stream().filter(Seats.Seat::ladies).count();
        var women = people.stream().mapToInt(Seated::women).sum();
        var all = people.stream().mapToInt(Seated::seats).sum();
        return all - Math.min(women, ladies) <= free.size() - ladies;
    }

    // ---- for the passenger

    /** Trips that a moved passenger can take instead, at the price already paid. */
    @Transactional(readOnly = true)
    List<OtherTrip> others(UUID bookingId) {
        var open = open(bookingId);
        return open.terms().mayChooseOther() ? possible(open).stream().map(target -> new OtherTrip(
                target.tripId(), target.company(), target.vehicle(), target.departsAt(), target.arrivesAt(), target.freeSeats())).toList() : List.of();
    }

    BookingDto.View accept(UUID bookingId) {
        var open = openForChange(bookingId, null);
        jdbc.sql("INSERT INTO transfer_responses (booking_transfer_id, response, responded_by) VALUES (?, 'ACCEPTED', ?)").params(open.move().id(), CurrentUser.id()).update();
        return bookings.get(bookingId);
    }

    BookingDto.View takeOther(UUID bookingId, UUID tripId) {
        mustBeOn();
        var open = openForChange(bookingId, tripId);
        if (!open.terms().mayChooseOther()) {
            throw conflict("ANSWER_NOT_POSSIBLE", "Another trip cannot be chosen here.");
        }
        var target = possible(open).stream().filter(other -> other.tripId().equals(tripId)).findFirst()
                .orElseThrow(() -> conflict("TRIP_NOT_POSSIBLE", "This trip cannot be chosen, or not any more."));
        var from = trip(open.move().toTripId());
        var transfer = decide(from, tripId, By.CUSTOMER);
        var replacement = move(transfer, from, target, open.booking(), firstOwners(List.of(open.booking())).get(bookingId), By.CUSTOMER);
        jdbc.sql("INSERT INTO transfer_responses (booking_transfer_id, response, replacement_id, responded_by) VALUES (?, 'OTHER_TRIP', ?, ?)")
                .params(open.move().id(), replacement, CurrentUser.id()).update();
        return bookings.get(bookingId);
    }

    BookingDto.View refuse(UUID bookingId) {
        var open = openForChange(bookingId, null);
        if (!open.terms().mayRefuse()) {
            throw conflict("ANSWER_NOT_POSSIBLE", "This move cannot be refused.");
        }
        payBack(open.move(), open.booking(), Moves.refund(open.terms(), open.move()), CurrentUser.id());
        return bookings.get(bookingId);
    }

    /** Pays those back who said nothing, if the terms of their move say so. */
    @Scheduled(fixedDelay = 60_000, initialDelay = 90_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void endWithoutAnswer() {
        var late = jdbc.sql("""
                SELECT m.id AS move_id, m.booking_id FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id AND t.requested_as <> 'CUSTOMER'
                JOIN business_rules r ON r.id = t.refusal_rule_id AND r.value->>'withoutAnswer' = 'REFUND' AND (r.value->>'allowed')::boolean
                JOIN bookings b ON b.id = m.booking_id AND b.trip_id = m.to_trip_id AND b.status = 'CONFIRMED' JOIN trips a ON a.id = m.to_trip_id
                WHERE now() > a.departs_at - make_interval(secs => (r.value->>'answerUntilHours')::float8 * 3600) AND a.departs_at > now()
                  AND NOT EXISTS (SELECT 1 FROM transfer_responses x WHERE x.booking_transfer_id = m.id) LIMIT 200
                """).query(Late.class).list();
        for (var one : late) {
            transaction.executeWithoutResult(state -> {
                var seen = moves.latest(List.of(one.bookingId())).get(one.bookingId());
                trips.stillRuns(seen.toTripId());
                var booking = lock(one.bookingId());
                var move = moves.latest(List.of(one.bookingId())).get(one.bookingId());
                if (move.id().equals(one.moveId()) && move.response() == null && move.bookingStatus().equals("CONFIRMED")) {
                    payBack(move, booking, Moves.refund(moves.terms(move.refusalRuleId()), move), null);
                }
            });
        }
    }

    private void payBack(Moves.Row move, Seated booking, BigDecimal refund, UUID actor) {
        jdbc.sql("INSERT INTO transfer_responses (booking_transfer_id, response, refund_amount, responded_by) VALUES (:move, 'REFUSED', :refund, :by)")
                .param("move", move.id()).param("refund", refund).param("by", actor, Types.OTHER).update();
        giveBack(booking.id(), move.toTripId());
        bookings.refused(booking.id(), refund, actor);
    }

    private record Open(Moves.Row move, TransferDto.Terms terms, Instant until, Seated booking) {}

    private Open open(UUID bookingId) {
        if (!bookings.isOwn(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
        var move = moves.latest(List.of(bookingId)).get(bookingId);
        if (move != null) {
            var terms = moves.terms(move.refusalRuleId());
            var until = Moves.answerBy(terms, trip(move.toTripId()).departsAt());
            if (Moves.answer(move, until) == Answer.WAITING) {
                return new Open(move, terms, until, booking(bookingId, ""));
            }
        }
        throw conflict("ANSWER_NOT_POSSIBLE", "There is nothing to answer for this booking, or the time is over.");
    }

    /** The trips first and then the booking, like everywhere else. */
    private Open openForChange(UUID bookingId, UUID otherTrip) {
        var seen = open(bookingId);
        tripMoves.lock(seen.move().toTripId(), otherTrip == null ? seen.move().toTripId() : otherTrip);
        lock(bookingId);
        return open(bookingId);
    }

    private List<TripMoves.Target> possible(Open open) {
        return tripMoves.targets(open.move().toTripId()).stream()
                .filter(target -> Instant.now().isBefore(Moves.answerBy(open.terms(), earlier(trip(open.move().toTripId()).departsAt(), target.departsAt()))))
                .filter(target -> fits(List.of(open.booking()), free(target.tripId()))).toList();
    }

    // ---- money

    private BigDecimal rest(Seated booking) {
        return booking.fareAmount().subtract(commission(booking));
    }

    private BigDecimal commission(Seated booking) {
        return pricing.share(booking.fareAmount(), booking.commissionRuleId());
    }

    private static BigDecimal listPrice(Seated booking, TripMoves.Target to) {
        return to.seatPrice().multiply(BigDecimal.valueOf(booking.seats()));
    }

    /** The receiving company earns its own price, but never more than what is left after the one commission. A company keeps what its own customer paid. */
    private Money money(Seated booking, TripMoves.Target to, UUID firstOwner, BusinessRules.Rule policy) {
        var rest = rest(booking);
        var receives = to.ownerId().equals(firstOwner) ? rest : listPrice(booking, to).min(rest);
        var difference = rest.subtract(receives);
        return new Money(booking.fareAmount(), commission(booking), receives, difference, toPlatform(difference, policy));
    }

    private static BigDecimal toPlatform(BigDecimal difference, BusinessRules.Rule policy) {
        if (difference.signum() == 0) {
            return BigDecimal.ZERO;
        }
        return policy == null || !"SHARE".equals(policy.value().get("method")) ? null
                : difference.multiply(new BigDecimal(policy.value().get("platformPercent").toString())).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    private static Money total(List<Money> parts) {
        return new Money(
                sum(parts.stream().map(Money::customersPaid).toList()), sum(parts.stream().map(Money::commission).toList()),
                sum(parts.stream().map(Money::receives).toList()), sum(parts.stream().map(Money::difference).toList()),
                parts.stream().anyMatch(part -> part.differenceToPlatform() == null) ? null : sum(parts.stream().map(Money::differenceToPlatform).toList()));
    }

    private static BigDecimal sum(List<BigDecimal> parts) {
        return parts.stream().reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    // ---- reading

    private static final String SEATED = """
            SELECT b.id, b.reference, b.passenger_id, b.original_trip_id, b.pickup_stop_id, b.dropoff_stop_id, b.fare_amount, b.commission_rule_id,
                   (SELECT count(*)::int FROM booking_passengers p WHERE p.booking_id = b.id) AS seats,
                   (SELECT count(*)::int FROM booking_passengers p WHERE p.booking_id = b.id AND p.gender = 'FEMALE') AS women,
                   (SELECT min(p.full_name) FROM booking_passengers p WHERE p.booking_id = b.id) AS full_name
            FROM bookings b\s""";

    private List<Seated> seated(UUID tripId) {
        return jdbc.sql(SEATED + "WHERE b.trip_id = ? AND b.status = 'CONFIRMED' AND b.booking_type = 'SEAT'"
                + " AND EXISTS (SELECT 1 FROM booking_seats s WHERE s.booking_id = b.id AND s.trip_id = b.trip_id AND s.released_at IS NULL) ORDER BY b.id").param(tripId).query(Seated.class).list();
    }

    /** Who sits where on this trip, for each booking. */
    private Map<UUID, List<Person>> travellers(List<Seated> bookings, UUID tripId) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT s.booking_id, s.passenger_id, coalesce(p.gender = 'FEMALE', false) AS woman, s.seat_fare, t.label
                FROM booking_seats s JOIN booking_passengers p ON p.id = s.passenger_id JOIN trip_seats t ON t.trip_id = s.trip_id AND t.seat_no = s.seat_no
                WHERE s.booking_id IN (:ids) AND s.trip_id = :trip AND s.released_at IS NULL ORDER BY s.seat_no
                """).param("ids", bookings.stream().map(Seated::id).toList()).param("trip", tripId).query(Person.class).list().stream()
                .collect(Collectors.groupingBy(Person::bookingId));
    }

    private Seated booking(UUID id, String lock) {
        return jdbc.sql(SEATED + "WHERE b.id = ?" + lock).param(id).query(Seated.class).single();
    }

    private Seated lock(UUID id) {
        return booking(id, " FOR UPDATE OF b");
    }

    private Map<UUID, UUID> firstOwners(List<Seated> people) {
        var first = trips.summaries(people.stream().map(Seated::originalTripId).collect(Collectors.toSet()));
        return people.stream().collect(Collectors.toMap(Seated::id, person -> first.get(person.originalTripId()).ownerId()));
    }

    private TripSales.Summary trip(UUID id) {
        var trip = trips.summaries(List.of(id)).get(id);
        if (trip == null) {
            throw noTrip();
        }
        return trip;
    }

    private TripSales.Summary own(UUID id) {
        var trip = trip(id);
        if (!trip.ownerId().equals(owners.current().id())) {
            throw noTrip();
        }
        return trip;
    }

    private void mustBeOn() {
        if (!enabled) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "TRANSFERS_OFF", "Moving passengers is not switched on yet.");
        }
    }

    private static Instant earlier(Instant one, Instant other) {
        return one.isBefore(other) ? one : other;
    }

    private static ApiException noTrip() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
