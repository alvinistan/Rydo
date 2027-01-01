package app.marketplace.trips;

import static app.marketplace.trips.TripRepository.time;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.pricing.Pricing;
import app.marketplace.routes.Routes;
import app.marketplace.trips.TripDto.DriverChoice;
import app.marketplace.trips.TripDto.DriverProblem;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.PlanSeat;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.StopInput;
import app.marketplace.trips.TripDto.StopKind;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripDto.VanChoice;
import app.marketplace.trips.TripDto.VanProblem;
import app.marketplace.trips.TripRepository.Assignment;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.vehicles.TripVehicles.TripVehicle;
import app.marketplace.vehicles.TripVehicles;
import java.security.SecureRandom;
import java.sql.Types;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Writes trips, for a company and for its daily services alike, so that both follow the same rules. The caller has already
 * checked whose trip it is and has locked it. Nobody is told here: the caller knows whether a message makes sense.
 */
@Component
@Transactional
class TripWriter {

    static final Duration TURNAROUND = Duration.ofMinutes(30);
    private static final Duration LONGEST = Duration.ofHours(36);
    private static final Duration FURTHEST = Duration.ofDays(180);
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    /**
     * Who writes.
     *
     * @param system true when a plan of the company is carried out without anybody asking for it now
     */
    record Actor(UUID userId, boolean system, boolean driver) {

        Actor(UUID userId, boolean system) {
            this(userId, system, false);
        }

        static Actor current() {
            return new Actor(CurrentUser.id(), false);
        }

        static Actor currentDriver() {
            return new Actor(CurrentUser.id(), false, true);
        }

        private UUID recorded() {
            return system ? null : userId;
        }
    }

    /** The recurring service and the day a trip belongs to. */
    record ServiceDay(UUID serviceId, LocalDate date) {}

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Routes routes;
    private final Seats seats;
    private final Pricing pricing;
    private final AuditRecorder audit;
    private final StatusHistory history;
    private final ZoneId zone;
    private final ApplicationEventPublisher events;
    private final SecureRandom random = new SecureRandom();

    TripWriter(
            JdbcClient jdbc, TripRepository trips, Drivers drivers, TripVehicles vehicles, Places places, Routes routes, Seats seats, Pricing pricing,
            AuditRecorder audit, StatusHistory history, MarketplaceProperties properties, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.routes = routes;
        this.seats = seats;
        this.pricing = pricing;
        this.audit = audit;
        this.history = history;
        this.zone = properties.timeZone();
        this.events = events;
    }

    /** The vans of the company with what stops each from driving at this time. */
    @Transactional(readOnly = true)
    List<VanChoice> vans(UUID owner, Product product, Instant departsAt, Instant arrivesAt) {
        checkTimes(departsAt, arrivesAt);
        var until = arrivesAt.plus(TURNAROUND);
        var busy = Set.copyOf(jdbc.sql("SELECT resource_id FROM occupancies WHERE period && tstzrange(?, ?)")
                .params(time(departsAt), time(until)).query(UUID.class).list());
        var away = drivers.away(owner, time(departsAt), time(until));
        var lastDay = LocalDate.ofInstant(until, zone);
        var percent = pricing.commission(owner, product.name()).percent();
        var people = drivers.ofOwner(owner).stream().filter(d -> !d.state().name().equals("INACTIVE")).toList();
        return vehicles.ofOwner(owner).stream().map(van -> {
            var usual = vehicles.usualDrivers(van.id(), departsAt);
            var problem = !van.onSale() ? VanProblem.NOT_APPROVED
                    : !vehicles.papersValidOn(van.id(), lastDay) ? VanProblem.PAPERS_END
                    : van.wholeOnly() && product == Product.SCHEDULED ? VanProblem.NO_SEATS
                    : busy.contains(van.id()) ? VanProblem.BUSY : null;
            var choices = people.stream()
                    .map(d -> new DriverChoice(d.id(), d.fullName(), usual.get(d.id()), problem(d, lastDay, away, busy)))
                    .sorted(Comparator.comparing((DriverChoice d) -> "PRIMARY".equals(d.role()) ? 0 : "BACKUP".equals(d.role()) ? 1 : 2)
                            .thenComparing(DriverChoice::fullName)).toList();
            var plan = vehicles.seats(van.layoutId());
            return new VanChoice(
                    van.id(), van.registrationNumber(), van.title(), plan.size() - closed(plan).size(),
                    plan.stream().map(seat -> new PlanSeat(seat.label(), seat.row(), seat.column(), seat.ladies(), seat.closed())).toList(),
                    van.wholeOnly(), percent, problem, choices);
        }).toList();
    }

    private static DriverProblem problem(Drivers.Driver driver, LocalDate lastDay, Set<UUID> away, Set<UUID> busy) {
        if (driver.userId() == null || !driver.verificationStatus().equals("VERIFIED") || driver.state().name().equals("SUSPENDED")) {
            return DriverProblem.NOT_APPROVED;
        }
        return !driver.mayDriveOn(lastDay) ? DriverProblem.LICENCE_ENDS
                : away.contains(driver.id()) ? DriverProblem.AWAY
                : busy.contains(driver.id()) ? DriverProblem.BUSY : null;
    }

    /** A draft. It reserves nothing. */
    UUID create(UUID owner, Product product, ServiceDay day, TripInput in, Actor actor) {
        var van = check(owner, in);
        var id = jdbc.sql("""
                INSERT INTO trips (reference, owner_id, product_type, scheduled_service_id, service_date, created_by, vehicle_id, route_id, origin_id,
                  destination_id, departs_at, arrives_at, turnaround, occupied, declared_mode, passenger_seats, layout_id, seat_price,
                  whole_vehicle_price, accepts_transfers, description, closed_seats, own_seats)
                VALUES (:reference, :owner, :product, :service, :date, :user, :vehicle, :route, :origin,
                  :destination, :departs, :arrives, :turnaround::interval, tstzrange(:departs, :until), :mode, :seats, :layout, :seatPrice,
                  :wholePrice, :transfers, :description, :closed::text[], :ownSeats)
                RETURNING id
                """).params(values(owner, van, in)).param("reference", reference()).param("product", product.name())
                .param("service", day == null ? null : day.serviceId(), Types.OTHER).param("date", day == null ? null : day.date(), Types.DATE)
                .param("user", actor.userId()).query(UUID.class).single();
        saveStops(owner, id, in);
        record(id, null, Status.DRAFT, "CREATE", null, actor);
        if (in.closedSeats() != null) {
            remember(id, null, ordered(vehicles.seats(van.layoutId()), in.closedSeats()), false, actor);
        }
        return id;
    }

    void change(Trip trip, TripInput in, Actor actor) {
        var van = check(trip.ownerId(), in);
        if (trip.serviceDate() != null && !LocalDate.ofInstant(in.departsAt(), zone).equals(trip.serviceDate())) {
            throw invalid("SERVICE_DAY_FIXED", "A trip of a daily service stays on its day.");
        }
        jdbc.sql("""
                UPDATE trips SET vehicle_id = :vehicle, route_id = :route, origin_id = :origin, destination_id = :destination, departs_at = :departs,
                  arrives_at = :arrives, occupied = tstzrange(:departs, :until), declared_mode = :mode, passenger_seats = :seats, layout_id = :layout,
                  seat_price = :seatPrice, whole_vehicle_price = :wholePrice, accepts_transfers = :transfers, description = :description,
                  closed_seats = :closed::text[], own_seats = :ownSeats, updated_at = now()
                WHERE id = :id AND owner_id = :owner
                """).params(values(trip.ownerId(), van, in)).param("id", trip.id()).update();
        jdbc.sql("DELETE FROM trip_stops WHERE trip_id = ?").param(trip.id()).update();
        saveStops(trip.ownerId(), trip.id(), in);
        log(trip.id(), "UPDATE", null, actor);
        var closed = trips.find(trip.id()).orElseThrow().closedSeats();
        if (in.closedSeats() != null && !closed.equals(trip.closedSeats())) {
            remember(trip.id(), trip.closedSeats(), closed, false, actor);
        }
    }

    /** Whether the seats that the company chose for this trip still fit the van. */
    boolean keepsOwnSeats(Trip trip, UUID vehicleId) {
        return trip.ownSeats() && trip.vehicleId().equals(vehicleId) && vehicles.byId(List.of(vehicleId)).get(vehicleId).layoutId().equals(trip.layoutId());
    }

    /** Opens and closes seats for this trip only. Once it is on sale, seats with a passenger stay as they are. */
    void changeSeats(Trip trip, Set<String> closed, Actor actor) {
        var draft = trip.status() == Status.DRAFT;
        if (!trip.canChangeSeats()) {
            throw conflict("SEATS_FIXED", "The seats of this trip cannot be changed any more.");
        }
        var layout = draft ? vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).layoutId() : trip.layoutId();
        var plan = vehicles.seats(layout);
        var labels = ordered(plan, closed);
        if (!draft) {
            seats.block(trip.id(), closed);
        }
        jdbc.sql("UPDATE trips SET closed_seats = :closed::text[], own_seats = true, layout_id = :layout, passenger_seats = :seats, updated_at = now() WHERE id = :id")
                .param("closed", array(labels)).param("layout", layout).param("seats", plan.size()).param("id", trip.id()).update();
        if (!labels.equals(trip.closedSeats())) {
            remember(trip.id(), trip.closedSeats(), labels, !draft, actor);
        }
    }

    private void remember(UUID id, List<String> before, List<String> after, boolean onSale, Actor actor) {
        jdbc.sql("INSERT INTO trip_seat_changes (trip_id, closed_before, closed_after, on_sale, changed_by) VALUES (?, ?::text[], ?::text[], ?, ?)")
                .params(id, before == null ? null : array(before), array(after), onSale, actor.userId()).update();
        audit.record(new AuditRecorder.Entry(
                actor.recorded(), actor.system() ? "SYSTEM" : "OWNER", "CHANGE_SEATS", "TRIP", id,
                before == null ? null : Map.of("notForSale", String.join(", ", before)), Map.of("notForSale", String.join(", ", after))));
    }

    /** Checked against the van, in the order of its seats. */
    private static List<String> ordered(List<TripVehicles.Seat> plan, Set<String> closed) {
        var labels = plan.stream().map(TripVehicles.Seat::label).filter(closed::contains).toList();
        if (labels.size() != closed.size()) {
            throw invalid("SEATS_WRONG", "The van has no such seat. Choose its seats again.");
        }
        if (labels.size() == plan.size()) {
            throw invalid("NO_SEATS_OPEN", "At least one seat must be for sale.");
        }
        return labels;
    }

    private static List<String> closed(List<TripVehicles.Seat> plan) {
        return plan.stream().filter(TripVehicles.Seat::closed).map(TripVehicles.Seat::label).toList();
    }

    private static String array(List<String> labels) {
        return "{" + String.join(",", labels) + "}";
    }

    /** Puts a draft on sale. From now on the van and the driver are taken for that time. */
    void sell(Owner owner, Trip trip, UUID driverId, Actor actor) {
        owner.mustSellVanTrips();
        checkTimes(trip.departsAt(), trip.arrivesAt());
        var van = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        if (!van.onSale() || !vehicles.papersValidOn(van.id(), LocalDate.ofInstant(trip.arrivesAt().plus(TURNAROUND), zone))) {
            throw conflict("VEHICLE_CANNOT_TRAVEL", "The vehicle is not approved, or a paper ends before the trip does.");
        }
        // The seats may have changed since the draft was written.
        var plan = vehicles.seats(van.layoutId());
        if (trip.ownSeats() && !van.layoutId().equals(trip.layoutId())) {
            throw conflict("SEATS_CHANGED", "The seats of the van have changed. Choose the seats of this trip again.");
        }
        if (van.wholeOnly() && trip.mode() != Mode.PRIVATE_ONLY) {
            throw noSeats();
        }
        var closed = trip.ownSeats() ? trip.closedSeats() : closed(plan);
        jdbc.sql("UPDATE trips SET passenger_seats = ?, layout_id = ?, closed_seats = ?::text[] WHERE id = ?")
                .params(plan.size(), van.layoutId(), array(closed), trip.id()).update();
        assign(trip, driverId, "ASSIGN", null, null, actor);
        try {
            jdbc.sql("UPDATE trips SET status = 'PUBLISHED', updated_at = now() WHERE id = ?").param(trip.id()).update();
        } catch (DataIntegrityViolationException e) {
            throw conflict("VEHICLE_BUSY", "This vehicle has another trip at that time.");
        }
        seats.create(trip.id(), plan.stream().map(seat -> new Seats.NewSeat(seat.label(), seat.ladies(), closed.contains(seat.label()))).toList());
        record(trip.id(), Status.DRAFT, Status.PUBLISHED, "PUBLISH", null, actor);
    }

    /**
     * Ends the sale and frees the van and the driver. Refused once somebody has booked.
     *
     * @return the driver who had the trip
     */
    Optional<UUID> takeOff(Trip trip, Status to, String action, String driverReason, String reason, Actor actor) {
        seats.remove(trip.id());
        return end(trip, to, action, driverReason, reason, actor);
    }

    /** The same for a trip whose passengers were all moved. Their old seats stay in the records. */
    Optional<UUID> closeEmpty(Trip trip, String reason, Actor actor) {
        if (!seats.counts(List.of(trip.id())).get(trip.id()).untouched()) {
            throw new IllegalStateException("The trip still has passengers");
        }
        seats.clear(trip.id());
        return end(trip, Status.CANCELLED, "CANCEL", reason, reason, actor);
    }

    private Optional<UUID> end(Trip trip, Status to, String action, String driverReason, String reason, Actor actor) {
        var assignment = Optional.ofNullable(trips.assignments(List.of(trip.id())).get(trip.id()));
        assignment.ifPresent(before -> {
            jdbc.sql("UPDATE trip_assignments SET status = 'RELEASED', ended_at = now() WHERE id = ?").param(before.id()).update();
            remember(trip.id(), "RELEASE", before.driverId(), null, driverReason, actor);
        });
        move(trip, to, action, reason, actor);
        return assignment.map(Assignment::driverId);
    }

    void move(Trip trip, Status to, String action, String reason, Actor actor) {
        jdbc.sql("""
                UPDATE trips SET status = :to, updated_at = now(),
                  actual_started_at = CASE WHEN :to = 'IN_PROGRESS' THEN now() ELSE actual_started_at END,
                  actual_completed_at = CASE WHEN :to = 'COMPLETED' THEN now() ELSE actual_completed_at END
                WHERE id = :id
                """).param("to", to.name()).param("id", trip.id()).update();
        record(trip.id(), trip.status(), to, action, reason, actor);
        if (to == Status.IN_PROGRESS) {
            events.publishEvent(new TripStarted(trip.id()));
        } else if (to == Status.COMPLETED || to == Status.CANCELLED) {
            events.publishEvent(new TripEnded(trip.id(), to == Status.COMPLETED));
        }
    }

    void replaceDriver(Trip trip, Assignment before, UUID driverId, String reason, Actor actor) {
        jdbc.sql("UPDATE trip_assignments SET status = 'REPLACED', ended_at = now() WHERE id = ?").param(before.id()).update();
        assign(trip, driverId, "REPLACE", before.driverId(), reason, actor);
        log(trip.id(), "REPLACE_DRIVER", Map.of("from", before.driverId().toString(), "to", driverId.toString(), "reason", reason), actor);
        events.publishEvent(new TripDriverReplaced(trip.id()));
    }

    private void assign(Trip trip, UUID driverId, String action, UUID previous, String reason, Actor actor) {
        var driver = drivers.ofOwner(trip.ownerId(), driverId);
        var until = trip.arrivesAt().plus(TURNAROUND);
        var problem = problem(driver, LocalDate.ofInstant(until, zone), drivers.away(trip.ownerId(), time(trip.departsAt()), time(until)), Set.of());
        if (problem != null) {
            throw conflict("DRIVER_CANNOT_DRIVE", "This driver is not approved, is away, or the licence ends before the trip does.");
        }
        try {
            jdbc.sql("""
                    INSERT INTO trip_assignments (trip_id, owner_id, driver_id, occupied, assigned_by)
                    SELECT id, owner_id, ?, occupied, ? FROM trips WHERE id = ?
                    """).params(driverId, actor.userId(), trip.id()).update();
        } catch (DataIntegrityViolationException e) {
            throw conflict("DRIVER_BUSY", "This driver has another trip at that time.");
        }
        remember(trip.id(), action, previous, driverId, reason, actor);
    }

    private void remember(UUID tripId, String action, UUID previous, UUID next, String reason, Actor actor) {
        jdbc.sql("""
                INSERT INTO driver_assignment_history (trip_id, action, previous_driver_id, new_driver_id, reason, performed_by)
                VALUES (:trip, :action, :previous, :next, :reason, :user)
                """).param("trip", tripId).param("action", action).param("previous", previous, Types.OTHER)
                .param("next", next, Types.OTHER).param("reason", reason).param("user", actor.userId()).update();
    }

    // ---- checks

    TripVehicle check(UUID owner, TripInput in) {
        checkTimes(in.departsAt(), in.arrivesAt());
        if (in.mode() != Mode.PRIVATE_ONLY && in.seatPrice() == null || in.mode() != Mode.SEAT_ONLY && in.wholeVehiclePrice() == null) {
            throw invalid("PRICE_MISSING", "Enter the price for a seat, for the whole van, or both, as you sell them.");
        }
        var van = vehicles.byId(List.of(in.vehicleId())).get(in.vehicleId());
        if (van == null || !van.ownerId().equals(owner)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "VEHICLE_NOT_FOUND", "There is no such vehicle.");
        }
        if (van.wholeOnly() && in.mode() != Mode.PRIVATE_ONLY) {
            throw noSeats();
        }
        checkStops(in);
        return van;
    }

    private static void checkTimes(Instant departsAt, Instant arrivesAt) {
        var now = Instant.now();
        if (!departsAt.isAfter(now) || departsAt.isAfter(now.plus(FURTHEST)) || !arrivesAt.isAfter(departsAt)
                || arrivesAt.isAfter(departsAt.plus(LONGEST))) {
            throw invalid("TIMES_WRONG", "A trip starts in the future, at most 180 days ahead, and takes at most 36 hours.");
        }
    }

    /** In the order of travel, inside the trip, and with somewhere to get on before somewhere to get off. */
    private static void checkStops(TripInput in) {
        if (in.stops().isEmpty()) {
            return;
        }
        var seen = new HashSet<UUID>();
        var before = in.departsAt();
        for (var stop : in.stops()) {
            if (stop.at().isBefore(before) || stop.at().isAfter(in.arrivesAt()) || !seen.add(stop.placeId())) {
                throw invalid("STOPS_WRONG", "Stops go in the order of travel, between departure and arrival, each place once.");
            }
            before = stop.at();
        }
        if (in.stops().getFirst().kind() != StopKind.PICKUP || in.stops().getLast().kind() != StopKind.DROPOFF) {
            throw invalid("STOPS_WRONG", "The first stop is a pickup and the last a drop-off.");
        }
    }

    private Map<String, Object> values(UUID owner, TripVehicle van, TripInput in) {
        var values = new HashMap<String, Object>();
        values.put("owner", owner);
        values.put("vehicle", van.id());
        values.put("route", routes.between(in.fromId(), in.toId()).id());
        values.put("origin", in.fromId());
        values.put("destination", in.toId());
        values.put("departs", time(in.departsAt()));
        values.put("arrives", time(in.arrivesAt()));
        values.put("until", time(in.arrivesAt().plus(TURNAROUND)));
        values.put("turnaround", TURNAROUND.toString());
        values.put("mode", in.mode().name());
        var plan = vehicles.seats(van.layoutId());
        values.put("seats", plan.size());
        values.put("closed", array(in.closedSeats() == null ? closed(plan) : ordered(plan, in.closedSeats())));
        values.put("ownSeats", in.closedSeats() != null);
        values.put("layout", van.layoutId());
        // A price that is not offered is not kept, so that nobody sells by it later.
        values.put("seatPrice", in.mode() == Mode.PRIVATE_ONLY ? null : in.seatPrice());
        values.put("wholePrice", in.mode() == Mode.SEAT_ONLY ? null : in.wholeVehiclePrice());
        values.put("transfers", in.acceptsTransfers());
        values.put("description", in.description() == null || in.description().isBlank() ? null : in.description().strip());
        return values;
    }

    /** Without stops of their own, people get on at the start and off at the end. */
    static List<StopInput> stops(TripInput in) {
        return in.stops().isEmpty()
                ? List.of(new StopInput(in.fromId(), StopKind.PICKUP, in.departsAt()), new StopInput(in.toId(), StopKind.DROPOFF, in.arrivesAt()))
                : in.stops();
    }

    private void saveStops(UUID owner, UUID tripId, TripInput in) {
        var stops = stops(in);
        for (int i = 0; i < stops.size(); i++) {
            var stop = stops.get(i);
            var place = places.usable(stop.placeId(), owner);
            jdbc.sql("INSERT INTO trip_stops (trip_id, stop_no, location_id, allows_pickup, allows_dropoff, planned_at) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(tripId, i + 1, place.id(), stop.kind() == StopKind.PICKUP, stop.kind() == StopKind.DROPOFF, time(stop.at())).update();
        }
    }

    private void record(UUID id, Status from, Status to, String action, String reason, Actor actor) {
        history.record(StatusHistory.Kind.TRIP, id, from == null ? null : from.name(), to.name(), actor.recorded(), reason);
        log(id, action, reason == null ? null : Map.of("reason", reason), actor);
    }

    private void log(UUID id, String action, Map<String, ?> after, Actor actor) {
        audit.record(new AuditRecorder.Entry(actor.recorded(), actor.system() ? "SYSTEM" : actor.driver() ? "DRIVER" : "OWNER", action, "TRIP", id, null, after));
    }

    /** Short enough to read out on the phone, without letters that look alike. */
    private String reference() {
        return "TR-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static ApiException noSeats() {
        return conflict("NO_SEATS", "This van has no seats to sell one by one. Sell it as a whole.");
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
