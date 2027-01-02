package app.marketplace.carsharing;

import static app.marketplace.carsharing.CarTripRepository.time;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.carsharing.CarOwnerDto.CheckStatus;
import app.marketplace.carsharing.CarTripDto.Journey;
import app.marketplace.carsharing.CarTripDto.Problem;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.StopInput;
import app.marketplace.carsharing.CarTripDto.Wish;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.routes.Routes;
import app.marketplace.vehicles.TripVehicles;
import app.marketplace.vehicles.TripVehicles.TripVehicle;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.sql.Types;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.json.JsonMapper;

/**
 * Writes shared trips, for one day and for every week alike. The caller has already checked whose trip it is and has
 * locked it. The database repeats every check of publishing, so that nothing can slip past in between.
 */
@Component
@Transactional
class CarTripWriter {

    static final String PRODUCT = "CAR_SHARING";
    private static final Duration FURTHEST = Duration.ofDays(180);
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    /** The weekly trip and the day that a trip belongs to. */
    record PlanDay(UUID planId, LocalDate date) {}

    /** @param lowest and highest are empty without a limit */
    record Limits(int detourKm, BigDecimal lowest, BigDecimal highest) {}

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final Drivers drivers;
    private final Owners owners;
    private final TripVehicles vehicles;
    private final Places places;
    private final Routes routes;
    private final BusinessRules rules;
    private final CheckRecords profiles;
    private final CheckRecords cars;
    private final JsonMapper json;
    private final ZoneId zone;
    private final SecureRandom random = new SecureRandom();

    CarTripWriter(
            JdbcClient jdbc, CarTripRepository trips, Drivers drivers, Owners owners, TripVehicles vehicles, Places places, Routes routes, BusinessRules rules,
            JsonMapper json, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.drivers = drivers;
        this.owners = owners;
        this.vehicles = vehicles;
        this.places = places;
        this.routes = routes;
        this.rules = rules;
        this.profiles = CheckRecords.owners(jdbc);
        this.cars = CheckRecords.cars(jdbc);
        this.json = json;
        this.zone = properties.timeZone();
    }

    /** A draft. It reserves nothing, and people can prepare one while their registration is being checked. */
    UUID create(Owner owner, Journey in, Instant departsAt, PlanDay day, UUID returnOf) {
        checkTime(departsAt);
        var car = check(owner.id(), in);
        var driver = CarOwners.self(drivers, owner).orElseThrow(
                () -> invalid("REGISTRATION_INCOMPLETE", "Send your details, licence, bank account and emergency contact first."));
        var id = jdbc.sql("""
                INSERT INTO cs_trips (reference, owner_id, vehicle_id, driver_id, origin_id, destination_id, plan_id, service_date, return_of_id, departs_at,
                  arrives_at, distance_m, shared_seats, seat_price, max_detour_km, luggage_per_passenger, luggage_kg, preferences)
                VALUES (:reference, :owner, :vehicle, :driver, :origin, :destination, :plan, :date, :returnOf, :departs, :arrives, :distance, :seats, :price,
                  :detour, :bags, :bagKg, :wishes::jsonb)
                RETURNING id
                """).params(values(in, car, departsAt)).param("reference", reference()).param("owner", owner.id()).param("driver", driver.id())
                .param("plan", day == null ? null : day.planId(), Types.OTHER).param("date", day == null ? null : day.date(), Types.DATE)
                .param("returnOf", returnOf, Types.OTHER).query(UUID.class).single();
        saveStops(owner.id(), id, in, departsAt);
        saveSeats(id, car, in.seats(), null);
        return id;
    }

    /** Only for drafts. The price of a day that was on sale stays, also when the weekly trip has a new one. */
    void change(Trip trip, Journey in, Instant departsAt) {
        checkTime(departsAt);
        var car = check(trip.ownerId(), in);
        var ladies = car.id().equals(trip.vehicleId()) ? ladies(trip.id()) : null;
        jdbc.sql("DELETE FROM cs_trip_seats WHERE trip_id = ?").param(trip.id()).update();
        jdbc.sql("DELETE FROM cs_trip_stops WHERE trip_id = ?").param(trip.id()).update();
        jdbc.sql("""
                UPDATE cs_trips SET vehicle_id = :vehicle, origin_id = :origin, destination_id = :destination, departs_at = :departs, arrives_at = :arrives,
                  distance_m = :distance, shared_seats = :seats, seat_price = :price, max_detour_km = :detour,
                  luggage_per_passenger = :bags, luggage_kg = :bagKg, preferences = :wishes::jsonb WHERE id = :id
                """).params(values(in, car, departsAt)).param("price", trip.priceFixed() ? trip.seatPrice() : in.seatPrice()).param("id", trip.id()).update();
        saveStops(trip.ownerId(), trip.id(), in, departsAt);
        saveSeats(trip.id(), car, in.seats(), ladies);
    }

    /** From now on the car and the driver are taken for that time, also for van trips. */
    void publish(Trip trip) {
        var problem = problem(trip);
        if (problem != null) {
            throw refused(problem);
        }
        // The car may have been approved for another number of seats since the draft was written.
        var car = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        if (mostSeats(car) != trip.sharedSeats()) {
            var ladies = ladies(trip.id());
            jdbc.sql("DELETE FROM cs_trip_seats WHERE trip_id = ?").param(trip.id()).update();
            jdbc.sql("UPDATE cs_trips SET shared_seats = ? WHERE id = ?").params(mostSeats(car), trip.id()).update();
            saveSeats(trip.id(), car, trip.openSeats(), ladies);
        }
        move(trip, Status.PUBLISHED);
    }

    void move(Trip trip, Status to) {
        move(trip, to, to == Status.CANCELLED && trip.bookedSeats() > 0);
    }

    /** @param letDown whether the owner cancels although passengers have paid */
    void move(Trip trip, Status to, boolean letDown) {
        guarded(() -> jdbc.sql("""
                UPDATE cs_trips SET status = :to, started_at = CASE WHEN :to = 'IN_PROGRESS' THEN now() ELSE started_at END,
                  completed_at = CASE WHEN :to = 'COMPLETED' THEN now() END, let_down = :down WHERE id = :id
                """).param("to", to.name()).param("down", letDown).param("id", trip.id()).update());
    }

    void offer(Trip trip, int seats) {
        if (seats > trip.sharedSeats()) {
            throw refused(Problem.TOO_MANY_SEATS);
        }
        if (seats < trip.bookedSeats() + trip.heldSeats()) {
            throw new ApiException(HttpStatus.CONFLICT, "CAR_TRIP_SEATS_BOOKED", "Passengers have already booked more seats than this.");
        }
        // Booked seats stay on offer, and then those with the lowest numbers.
        jdbc.sql("""
                UPDATE cs_trip_seats s SET blocked = o.place > :seats, booking_id = CASE WHEN o.place > :seats THEN NULL ELSE s.booking_id END
                FROM (SELECT x.seat_no, row_number() OVER (ORDER BY coalesce(cs_keeps_seats(b), false) DESC, x.seat_no) AS place
                      FROM cs_trip_seats x LEFT JOIN cs_bookings b ON b.id = x.booking_id WHERE x.trip_id = :trip) o
                WHERE s.trip_id = :trip AND s.seat_no = o.seat_no
                """).param("seats", seats).param("trip", trip.id()).update();
    }

    /** Seats that somebody has booked keep what they were, and the answer does not show it. */
    void ladies(Trip trip, Set<Integer> seatNos) {
        if (!jdbc.sql("SELECT seat_no::int FROM cs_trip_seats WHERE trip_id = ?").param(trip.id()).query(Integer.class).list().containsAll(seatNos)) {
            throw invalid("SEATS_WRONG", "This car has no such seat.");
        }
        jdbc.sql("""
                UPDATE cs_trip_seats s SET ladies = s.seat_no = ANY (:seats::smallint[]) WHERE s.trip_id = :trip
                  AND NOT EXISTS (SELECT 1 FROM cs_bookings b WHERE b.id = s.booking_id AND cs_keeps_seats(b))
                """).param("trip", trip.id()).param("seats", seatNos.stream().map(String::valueOf).collect(Collectors.joining(",", "{", "}"))).update();
    }

    /** Only for a day of a weekly trip that nobody has asked for. */
    void remove(Trip trip) {
        for (var table : List.of("cs_trip_seats", "cs_trip_stops")) {
            jdbc.sql("DELETE FROM " + table + " WHERE trip_id = ?").param(trip.id()).update();
        }
        jdbc.sql("DELETE FROM cs_trips WHERE id = ? AND status = 'DRAFT'").param(trip.id()).update();
    }

    // ---- what may go on sale

    @Transactional(readOnly = true)
    Problem problem(Trip trip) {
        var owner = owners.find(trip.ownerId()).orElseThrow();
        var car = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        var problem = problem(owner, car, drivers.find(trip.driverId()).orElseThrow(), trip.departsAt(), trip.arrivesAt());
        if (problem != null) {
            return problem;
        }
        var limits = limits(owner.id());
        return trip.openSeats() > mostSeats(car) ? Problem.TOO_MANY_SEATS
                : trip.detourKm() > limits.detourKm() ? Problem.DETOUR_TOO_LONG
                : priceProblem(limits, trip.seatPrice());
    }

    /** What stops this car and driver at this time, whatever the trip asks for. */
    @Transactional(readOnly = true)
    Problem problem(Owner owner, TripVehicle car, Drivers.Driver driver, Instant departsAt, Instant arrivesAt) {
        var lastDay = LocalDate.ofInstant(arrivesAt, zone);
        if (!departsAt.isAfter(Instant.now())) {
            return Problem.IN_THE_PAST;
        }
        if (!owner.isVerified() || !approved(profiles, owner.id())) {
            return Problem.OWNER_NOT_APPROVED;
        }
        if (!car.onSale() || !approved(cars, car.id())) {
            return Problem.CAR_NOT_APPROVED;
        }
        if (driver == null || !driver.verificationStatus().equals("VERIFIED") || Set.of("SUSPENDED", "INACTIVE").contains(driver.state().name())) {
            return Problem.DRIVER_NOT_APPROVED;
        }
        if (!vehicles.papersValidOn(car.id(), lastDay)) {
            return Problem.CAR_PAPERS_END;
        }
        if (!driver.mayDriveOn(lastDay)) {
            return Problem.LICENCE_ENDS;
        }
        if (!jdbc.sql("SELECT cs_open(?)").param(time(departsAt)).query(Boolean.class).single()) {
            return Problem.CLOSED;
        }
        if (drivers.away(owner.id(), time(departsAt), time(arrivesAt)).contains(driver.id())) {
            return Problem.DRIVER_AWAY;
        }
        var busy = jdbc.sql("SELECT EXISTS (SELECT 1 FROM occupancies WHERE resource_id IN (:who) AND period && tstzrange(:from, :until))")
                .param("who", List.of(car.id(), driver.id())).param("from", time(departsAt)).param("until", time(arrivesAt)).query(Boolean.class).single();
        return busy ? Problem.BUSY : null;
    }

    /** Before the car is approved for Car Sharing, its passenger seats count. */
    int mostSeats(TripVehicle car) {
        var all = vehicles.seats(car.layoutId()).size();
        return cars.find(car.id()).map(CheckRecords.Entry::maxSharedSeats).map(most -> Math.min(most, all)).orElse(all);
    }

    Limits limits(UUID ownerId) {
        var price = rules.current("CS_SEAT_PRICE", ownerId, PRODUCT).value();
        return new Limits(
                number(rules.current("CS_DETOUR", ownerId, PRODUCT).value().get("maxKm")).intValue(), number(price.get("minimum")), number(price.get("maximum")));
    }

    BigDecimal commission(UUID ownerId) {
        return number(rules.current("COMMISSION", ownerId, PRODUCT).value().get("percent"));
    }

    private static BigDecimal number(Object value) {
        return value == null ? null : new BigDecimal(value.toString());
    }

    private static Problem priceProblem(Limits limits, BigDecimal price) {
        return limits.lowest() != null && price.compareTo(limits.lowest()) < 0 ? Problem.PRICE_TOO_LOW
                : limits.highest() != null && price.compareTo(limits.highest()) > 0 ? Problem.PRICE_TOO_HIGH : null;
    }

    private static boolean approved(CheckRecords checks, UUID id) {
        return checks.find(id).filter(entry -> entry.status() == CheckStatus.VERIFIED).isPresent();
    }

    // ---- the journey

    /** @return the car */
    TripVehicle check(UUID ownerId, Journey in) {
        if (in.fromId().equals(in.toId())) {
            throw invalid("SAME_PLACE", "Choose two different places.");
        }
        var seen = new HashSet<>(Set.of(in.fromId(), in.toId()));
        var before = 0;
        for (var stop : in.stops()) {
            if (stop.minutes() < before || stop.minutes() > in.minutes() || !seen.add(stop.placeId()) || !stop.pickup() && !stop.dropoff()) {
                throw invalid("STOPS_WRONG", "Stops go in the order of travel, between departure and arrival, each place once.");
            }
            before = stop.minutes();
        }
        var car = vehicles.ofOwner(ownerId).stream().filter(vehicle -> vehicle.id().equals(in.vehicleId())).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "VEHICLE_NOT_FOUND", "There is no such vehicle."));
        if (in.seats() > mostSeats(car)) {
            throw refused(Problem.TOO_MANY_SEATS);
        }
        return car;
    }

    /** The same journey the other way round. */
    static Journey back(Journey in) {
        var stops = in.stops().reversed().stream()
                .map(stop -> new StopInput(stop.placeId(), stop.dropoff(), stop.pickup(), in.minutes() - stop.minutes())).toList();
        return new Journey(
                in.toId(), in.fromId(), in.minutes(), stops, in.vehicleId(), in.seats(), in.seatPrice(), in.detourKm(), in.bags(), in.bagKg(),
                in.wishes());
    }

    private static void checkTime(Instant departsAt) {
        var now = Instant.now();
        if (!departsAt.isAfter(now) || departsAt.isAfter(now.plus(FURTHEST))) {
            throw invalid("TIMES_WRONG", "A trip starts in the future, at most 180 days ahead, and takes at most 36 hours.");
        }
    }

    private Map<String, Object> values(Journey in, TripVehicle car, Instant departsAt) {
        var values = new HashMap<String, Object>();
        values.put("vehicle", car.id());
        values.put("origin", in.fromId());
        values.put("destination", in.toId());
        values.put("departs", time(departsAt));
        values.put("arrives", time(departsAt.plus(Duration.ofMinutes(in.minutes()))));
        values.put("distance", routes.between(in.fromId(), in.toId()).distanceM());
        values.put("seats", mostSeats(car));
        values.put("price", in.seatPrice());
        values.put("detour", in.detourKm());
        values.put("bags", in.bags());
        values.put("bagKg", in.bagKg());
        values.put("wishes", json.writeValueAsString(in.wishes().stream().collect(Collectors.toMap(Wish::name, wish -> true, (a, b) -> a, TreeMap::new))));
        return values;
    }

    /** People get on at the start, off at the end, and at the places in between as the owner says. */
    private void saveStops(UUID ownerId, UUID tripId, Journey in, Instant departsAt) {
        var all = new ArrayList<StopInput>();
        all.add(new StopInput(in.fromId(), true, false, 0));
        all.addAll(in.stops());
        all.add(new StopInput(in.toId(), false, true, in.minutes()));
        for (int i = 0; i < all.size(); i++) {
            var stop = all.get(i);
            var place = places.usable(stop.placeId(), ownerId);
            jdbc.sql("""
                    INSERT INTO cs_trip_stops (trip_id, stop_no, label, location_id, geo, allows_pickup, allows_dropoff, planned_at)
                    VALUES (?, ?, ?, ?, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ?, ?, ?)
                    """).params(
                    tripId, i + 1, place.nameEn(), place.id(), place.longitude(), place.latitude(), stop.pickup(), stop.dropoff(),
                    time(departsAt.plus(Duration.ofMinutes(stop.minutes())))).update();
        }
    }

    private Set<String> ladies(UUID tripId) {
        return Set.copyOf(jdbc.sql("SELECT label FROM cs_trip_seats WHERE trip_id = ? AND ladies").param(tripId).query(String.class).list());
    }

    /**
     * All seats that the car may share. Those above the wanted number stay with the owner.
     *
     * @param ladies labels of the seats for women, or null to take them from the car
     */
    private void saveSeats(UUID tripId, TripVehicle car, int open, Set<String> ladies) {
        var most = mostSeats(car);
        var labels = vehicles.seats(car.layoutId());
        for (int no = 1; no <= most; no++) {
            var seat = labels.get(no - 1);
            jdbc.sql("INSERT INTO cs_trip_seats (trip_id, seat_no, shared_seats, label, blocked, ladies) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(tripId, no, most, seat.label(), no > open, ladies == null ? seat.ladies() : ladies.contains(seat.label())).update();
        }
    }

    private static void guarded(Runnable update) {
        try {
            update.run();
        } catch (DataIntegrityViolationException e) {
            var busy = String.valueOf(e.getMostSpecificCause().getMessage()).contains("busy_in_one_service_at_a_time");
            throw busy ? refused(Problem.BUSY)
                    : new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_POSSIBLE", "Something changed in the meantime. Load the trip again.");
        }
    }

    static ApiException refused(Problem problem) {
        return new ApiException(HttpStatus.CONFLICT, "CAR_TRIP_" + problem.name(), "The trip cannot go on sale: " + problem.name().toLowerCase().replace('_', ' ') + ".");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    /** Short enough to read out on the phone, without letters that look alike. */
    private String reference() {
        return "CT-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }
}
