package app.marketplace.carsharing;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.carsharing.CarDeskDto.BookingRow;
import app.marketplace.carsharing.CarDeskDto.Money;
import app.marketplace.carsharing.CarDeskDto.OfferRow;
import app.marketplace.carsharing.CarDeskDto.Payout;
import app.marketplace.carsharing.CarDeskDto.Period;
import app.marketplace.carsharing.CarDeskDto.Step;
import app.marketplace.carsharing.CarDeskDto.Trail;
import app.marketplace.carsharing.CarDeskDto.TripRow;
import app.marketplace.carsharing.CarDeskDto.What;
import app.marketplace.carsharing.CarDeskDto.Who;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.error.ApiException;
import app.marketplace.locations.Places;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What the team sees of all shared trips, bookings and price offers. */
@Service
@Transactional(readOnly = true)
class CarDesk {

    private static final int MOST = 200;

    /** With t as the trip. A trip that nobody started stays under way until its owner finishes or cancels it. */
    private static String during(Period period) {
        return switch (period) {
            case PLANNED -> "t.status = 'PUBLISHED' AND t.departs_at > now()";
            case UNDERWAY -> "(t.status = 'IN_PROGRESS' OR t.status = 'PUBLISHED' AND t.departs_at <= now())";
            case ENDED -> "t.status IN ('COMPLETED','CANCELLED')";
        };
    }

    private static String order(Period period) {
        return period == Period.ENDED ? "t.departs_at DESC" : "t.departs_at";
    }

    private record Booked(
            UUID id, String reference, CarBookingDto.Status status, UUID tripId, UUID passengerId, UUID offerId, UUID commissionRuleId, int seatCount, BigDecimal seatPrice,
            BigDecimal total, Instant createdAt) {}

    private static final String BOOKINGS = """
            SELECT b.id, b.reference, b.status, b.trip_id, b.passenger_id, b.offer_id, b.commission_rule_id, b.seat_count::int, b.seat_price,
                   b.fare_amount + b.passenger_fee AS total, b.created_at
            FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id JOIN users u ON u.id = b.passenger_id\s""";

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarPeople people;
    private final Places places;
    private final TripVehicles vehicles;
    private final BusinessRules rules;

    CarDesk(JdbcClient jdbc, CarTripRepository trips, CarPeople people, Places places, TripVehicles vehicles, BusinessRules rules) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.people = people;
        this.places = places;
        this.vehicles = vehicles;
        this.rules = rules;
    }

    // ---- trips

    List<TripRow> trips(Period period, String text) {
        return rows(jdbc.sql(CarTripRepository.SELECT + """
                JOIN owners o ON o.id = t.owner_id JOIN vehicles v ON v.id = t.vehicle_id
                WHERE %s AND (t.reference ILIKE :text OR o.display_name ILIKE :text OR v.registration_number ILIKE :text) ORDER BY %s, t.id LIMIT %d
                """.formatted(during(period), order(period), MOST)).param("text", part(text)).query(Trip.class).list());
    }

    TripRow trip(UUID id) {
        return rows(List.of(trips.find(id).orElseThrow())).getFirst();
    }

    private List<TripRow> rows(List<Trip> list) {
        var names = names(list);
        var hosts = owners(list);
        var cars = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        return list.stream().map(t -> new TripRow(
                t.id(), t.reference(), t.status(), names.get(t.originId()), names.get(t.destinationId()), t.departsAt(), t.ownerId(), hosts.get(t.ownerId()).name(),
                t.vehicleId(), cars.get(t.vehicleId()).title(), cars.get(t.vehicleId()).registrationNumber(), t.seatPrice(), t.negotiable(), t.openSeats(), t.bookedSeats(),
                t.planId() != null, t.withdrawnReason())).toList();
    }

    // ---- bookings

    List<BookingRow> bookings(Period period, String text) {
        return bookings(jdbc.sql(BOOKINGS + "WHERE %s AND (b.reference ILIKE :text OR o.display_name ILIKE :text OR u.full_name ILIKE :text) ORDER BY %s, b.created_at LIMIT %d"
                .formatted(during(period), order(period), MOST)).param("text", part(text)).query(Booked.class).list());
    }

    private List<BookingRow> bookings(List<Booked> list) {
        var on = trips.byId(list.stream().map(Booked::tripId).collect(Collectors.toSet()));
        var names = names(on.values());
        var hosts = owners(on.values());
        var travellers = people.names(list.stream().map(Booked::passengerId).collect(Collectors.toSet()));
        return list.stream().map(b -> {
            var trip = on.get(b.tripId());
            return new BookingRow(
                    b.id(), b.reference(), b.status(), travellers.getOrDefault(b.passengerId(), ""), hosts.get(trip.ownerId()).name(), names.get(trip.originId()),
                    names.get(trip.destinationId()), trip.departsAt(), b.seatCount(), b.seatPrice(), b.total(), b.createdAt());
        }).toList();
    }

    // ---- price offers

    List<OfferRow> offers(boolean open) {
        record Offered(
                UUID id, CarPriceOfferDto.Status status, UUID tripId, UUID passengerId, int seatCount, BigDecimal seatPrice, Instant validUntil, String booking) {}
        // An offer that nobody answered in time is closed soon after. Until then it does not count as open.
        var list = jdbc.sql("""
                SELECT f.id, CASE WHEN f.status IN ('SENT','COUNTERED','ACCEPTED') AND f.valid_until <= now() AND k.reference IS NULL THEN 'EXPIRED' ELSE f.status END AS status,
                       f.trip_id, f.passenger_id, f.seat_count::int, f.seat_price, f.valid_until, k.reference AS booking
                FROM cs_offers f
                LEFT JOIN cs_bookings k ON k.offer_id = f.id AND k.status IN ('CONFIRMED','COMPLETED','NO_SHOW')
                WHERE f.status <> 'NEW' AND (NOT :open OR f.status IN ('SENT','COUNTERED','ACCEPTED') AND f.valid_until > now() AND k.reference IS NULL)
                ORDER BY f.created_at DESC LIMIT %d
                """.formatted(MOST)).param("open", open).query(Offered.class).list();
        var on = trips.byId(list.stream().map(Offered::tripId).collect(Collectors.toSet()));
        var names = names(on.values());
        var hosts = owners(on.values());
        var travellers = people.names(list.stream().map(Offered::passengerId).collect(Collectors.toSet()));
        return list.stream().map(f -> {
            var trip = on.get(f.tripId());
            return new OfferRow(
                    f.id(), f.status(), travellers.getOrDefault(f.passengerId(), ""), hosts.get(trip.ownerId()).name(), names.get(trip.originId()),
                    names.get(trip.destinationId()), trip.departsAt(), f.seatCount(), trip.seatPrice(), f.seatPrice(), f.validUntil(), f.booking());
        }).toList();
    }

    // ---- one booking

    Trail trail(String reference) {
        var booking = jdbc.sql(BOOKINGS + "WHERE b.reference = upper(?)").param(reference.strip()).query(Booked.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
        var trip = trips.find(booking.tripId()).orElseThrow();
        var owner = owners(List.of(trip)).get(trip.ownerId());
        record Move(Instant at, String step, UUID actor, BigDecimal amount) {}
        var moves = jdbc.sql("SELECT created_at AS at, action AS step, actor_id AS actor, seat_price AS amount FROM cs_offer_steps WHERE offer_id = :offer::uuid ORDER BY step_no")
                .param("offer", booking.offerId(), java.sql.Types.OTHER).query(Move.class).list();
        var states = jdbc.sql("""
                SELECT created_at AS at, to_status AS step, actor_id AS actor, CASE to_status WHEN 'CONFIRMED' THEN :total::numeric END AS amount
                FROM status_history WHERE entity_type = 'CAR_BOOKING' AND entity_id = :id ORDER BY id
                """).param("id", booking.id()).param("total", booking.total()).query(Move.class).list();
        var names = people.names(Stream.concat(moves.stream(), states.stream()).map(Move::actor).filter(java.util.Objects::nonNull).collect(Collectors.toSet()));
        Function<Move, Who> who = move -> move.actor() == null ? Who.SYSTEM
                : move.actor().equals(booking.passengerId()) ? Who.PASSENGER : move.actor().equals(owner.userId()) ? Who.OWNER : Who.TEAM;
        var steps = new ArrayList<Step>();
        moves.forEach(move -> steps.add(new Step(move.at(), offerStep(move.step()), who.apply(move), names.get(move.actor()), move.amount())));
        states.forEach(move -> steps.add(new Step(move.at(), bookingStep(move.step()), who.apply(move), names.get(move.actor()), move.amount())));
        record Line(Instant at, String entry, BigDecimal customer, BigDecimal fee, BigDecimal commission, BigDecimal owner) {

            boolean complaint() {
                return entry.equals("COMPLAINT");
            }
        }
        var lines = jdbc.sql("""
                SELECT created_at AS at, entry, customer_amount AS customer, fee_amount AS fee, commission_amount AS commission, owner_amount AS owner
                FROM cs_money_lines WHERE booking_id = ? ORDER BY entry, created_at
                """).param(booking.id()).query(Line.class).list();
        for (var line : lines) {
            var back = !line.entry().equals("BOOKING");
            if (back) {
                steps.add(new Step(line.at(), line.complaint() ? What.COMPLAINT_PAID : What.MONEY_BACK, Who.SYSTEM, null, line.customer().negate()));
            }
            if (!line.complaint()) {
                steps.add(new Step(line.at(), back ? What.COMMISSION_BACK : What.COMMISSION, Who.SYSTEM, null, line.commission().abs()));
            }
            if (!line.complaint() || line.owner().signum() != 0) {
                steps.add(new Step(line.at(), back ? What.EARNING_BACK : What.EARNING, Who.SYSTEM, null, line.owner().abs()));
            }
        }
        var complaints = lines.stream().filter(Line::complaint).toList();
        var fares = lines.stream().filter(line -> !line.complaint()).toList();
        // Steps of the same moment stay in the order in which they were added.
        steps.sort(Comparator.comparing(Step::at));
        var payout = jdbc.sql("""
                SELECT s.id, s.payout_on AS "on", s.status = 'PAID' AS paid FROM settlements s
                WHERE s.id = (SELECT settlement_id FROM cs_money_lines WHERE booking_id = ? AND entry = 'BOOKING')
                """).param(booking.id()).query(Payout.class).optional().orElse(null);
        return new Trail(
                bookings(List.of(booking)).getFirst(), trip.ownerId(), trip.reference(),
                new BigDecimal(rules.byId(booking.commissionRuleId()).value().get("percent").toString()), steps,
                lines.isEmpty() ? null : new Money(sum(lines, Line::customer), sum(fares, Line::fee), sum(lines, Line::commission), sum(lines, Line::owner),
                        sum(complaints, Line::fee).negate()), payout);
    }

    private static What offerStep(String action) {
        return switch (action) {
            case "OFFER" -> What.PRICE_OFFERED;
            case "COUNTER" -> What.PRICE_COUNTERED;
            case "ACCEPT" -> What.PRICE_ACCEPTED;
            case "REFUSE" -> What.PRICE_REFUSED;
            case "WITHDRAW" -> What.OFFER_WITHDRAWN;
            default -> What.OFFER_EXPIRED;
        };
    }

    private static What bookingStep(String status) {
        return switch (CarBookingDto.Status.valueOf(status)) {
            case PENDING_PAYMENT -> What.SEATS_HELD;
            case CONFIRMED -> What.PAID;
            case EXPIRED -> What.NOT_PAID;
            case CANCELLED -> What.CANCELLED;
            case COMPLETED -> What.TRAVELLED;
            case NO_SHOW -> What.NOT_THERE;
        };
    }

    private static <T> BigDecimal sum(List<T> lines, Function<T, BigDecimal> part) {
        return lines.stream().map(part).reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    // ----

    private record Host(UUID id, UUID userId, String name) {}

    private Map<UUID, Host> owners(Collection<Trip> list) {
        return list.isEmpty() ? Map.of() : jdbc.sql("SELECT id, user_id, display_name AS name FROM owners WHERE id IN (:ids)")
                .param("ids", list.stream().map(Trip::ownerId).collect(Collectors.toSet())).query(Host.class).list().stream().collect(Collectors.toMap(Host::id, host -> host));
    }

    private Map<UUID, Places.Name> names(Collection<Trip> list) {
        return places.byId(list.stream().flatMap(trip -> Stream.of(trip.originId(), trip.destinationId())).collect(Collectors.toSet())).entrySet().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, place -> place.getValue().name()));
    }

    /** What people type is no pattern. */
    private static String part(String text) {
        return "%" + text.strip().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%";
    }
}
