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
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.routes.Routes;
import app.marketplace.trips.TripDto.DriverChoice;
import app.marketplace.trips.TripDto.DriverProblem;
import app.marketplace.trips.TripDto.DriverView;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.StopInput;
import app.marketplace.trips.TripDto.StopKind;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripDto.VanChoice;
import app.marketplace.trips.TripDto.VanProblem;
import app.marketplace.trips.TripDto.VehicleView;
import app.marketplace.trips.TripDto.View;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.vehicles.TripVehicles;
import app.marketplace.vehicles.TripVehicles.TripVehicle;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What a company does with its trips. A draft reserves nothing. Putting it on sale reserves the van and the driver until
 * 30 minutes after the arrival, and the database refuses a second trip in that time.
 */
@Service
@Transactional
class CompanyTrips {

    private static final Duration TURNAROUND = Duration.ofMinutes(30);
    private static final Duration LONGEST = Duration.ofHours(36);
    private static final Duration FURTHEST = Duration.ofDays(180);
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Routes routes;
    private final Seats seats;
    private final Pricing pricing;
    private final AuditRecorder audit;
    private final StatusHistory history;
    private final ApplicationEventPublisher events;
    private final ZoneId zone;
    private final SecureRandom random = new SecureRandom();

    CompanyTrips(
            JdbcClient jdbc, TripRepository trips, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Routes routes, Seats seats,
            Pricing pricing, AuditRecorder audit, StatusHistory history, ApplicationEventPublisher events, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.routes = routes;
        this.seats = seats;
        this.pricing = pricing;
        this.audit = audit;
        this.history = history;
        this.events = events;
        this.zone = properties.timeZone();
    }

    /** Trips of the last 90 days and all that are planned, in the order of departure. */
    @Transactional(readOnly = true)
    List<View> list() {
        return views(jdbc.sql(TripRepository.SELECT + "WHERE t.owner_id = ? AND t.departs_at > now() - interval '90 days' ORDER BY t.departs_at")
                .param(owners.current().id()).query(Trip.class).list());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        return view(own(owners.current().id(), trips.find(id).orElseThrow(CompanyTrips::notFound)));
    }

    /** The vans of the company with what stops each from driving at this time. */
    @Transactional(readOnly = true)
    List<VanChoice> vans(Instant departsAt, Instant arrivesAt) {
        checkTimes(departsAt, arrivesAt);
        var owner = owners.current();
        var until = arrivesAt.plus(TURNAROUND);
        var busy = Set.copyOf(jdbc.sql("SELECT resource_id FROM occupancies WHERE period && tstzrange(?, ?)")
                .params(time(departsAt), time(until)).query(UUID.class).list());
        var away = drivers.away(owner.id(), time(departsAt), time(until));
        var lastDay = LocalDate.ofInstant(until, zone);
        var percent = pricing.commission(owner.id(), Product.RETURN_TRIP.name()).percent();
        var people = drivers.ofOwner(owner.id()).stream().filter(d -> !d.state().name().equals("INACTIVE")).toList();
        return vehicles.ofOwner(owner.id()).stream().map(van -> {
            var usual = vehicles.usualDrivers(van.id(), departsAt);
            var problem = !van.onSale() ? VanProblem.NOT_APPROVED
                    : !vehicles.papersValidOn(van.id(), lastDay) ? VanProblem.PAPERS_END
                    : busy.contains(van.id()) ? VanProblem.BUSY : null;
            var choices = people.stream()
                    .map(d -> new DriverChoice(d.id(), d.fullName(), usual.get(d.id()), problem(d, lastDay, away, busy)))
                    .sorted(Comparator.comparing((DriverChoice d) -> "PRIMARY".equals(d.role()) ? 0 : "BACKUP".equals(d.role()) ? 1 : 2)
                            .thenComparing(DriverChoice::fullName)).toList();
            return new VanChoice(van.id(), van.registrationNumber(), van.title(), vehicles.seats(van.layoutId()).size(), percent, problem, choices);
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

    View create(TripInput in) {
        var owner = owners.currentForChange().id();
        var van = check(owner, in);
        var id = jdbc.sql("""
                INSERT INTO trips (reference, owner_id, product_type, created_by, vehicle_id, route_id, origin_id, destination_id, departs_at, arrives_at,
                  turnaround, occupied, declared_mode, passenger_seats, layout_id, seat_price, whole_vehicle_price, accepts_transfers, description)
                VALUES (:reference, :owner, 'RETURN_TRIP', :user, :vehicle, :route, :origin, :destination, :departs, :arrives,
                  :turnaround::interval, tstzrange(:departs, :until), :mode, :seats, :layout, :seatPrice, :wholePrice, :transfers, :description)
                RETURNING id
                """).params(values(owner, van, in)).param("reference", reference()).param("user", CurrentUser.id()).query(UUID.class).single();
        saveStops(owner, id, in);
        record(id, null, Status.DRAFT, "CREATE", null);
        return get(id);
    }

    View update(UUID id, TripInput in) {
        var owner = owners.currentForChange().id();
        ownDraft(owner, id);
        var van = check(owner, in);
        jdbc.sql("""
                UPDATE trips SET vehicle_id = :vehicle, route_id = :route, origin_id = :origin, destination_id = :destination, departs_at = :departs,
                  arrives_at = :arrives, occupied = tstzrange(:departs, :until), declared_mode = :mode, passenger_seats = :seats, layout_id = :layout,
                  seat_price = :seatPrice, whole_vehicle_price = :wholePrice, accepts_transfers = :transfers, description = :description, updated_at = now()
                WHERE id = :id AND owner_id = :owner
                """).params(values(owner, van, in)).param("id", id).update();
        jdbc.sql("DELETE FROM trip_stops WHERE trip_id = ?").param(id).update();
        saveStops(owner, id, in);
        log(id, "UPDATE", null);
        return get(id);
    }

    View publish(UUID id, UUID driverId) {
        var owner = owners.currentForChange();
        if (!owner.isVerified()) {
            throw conflict("COMPANY_NOT_VERIFIED", "Your company must be approved before it can sell trips.");
        }
        var trip = ownDraft(owner.id(), id);
        checkTimes(trip.departsAt(), trip.arrivesAt());
        var van = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        if (!van.onSale() || !vehicles.papersValidOn(van.id(), LocalDate.ofInstant(trip.arrivesAt().plus(TURNAROUND), zone))) {
            throw conflict("VEHICLE_CANNOT_TRAVEL", "The vehicle is not approved, or a paper ends before the trip does.");
        }
        // The seats may have changed since the draft was written.
        var plan = vehicles.seats(van.layoutId());
        jdbc.sql("UPDATE trips SET passenger_seats = ?, layout_id = ? WHERE id = ?").params(plan.size(), van.layoutId(), id).update();
        assign(trip, driverId, "ASSIGN", null, null);
        try {
            jdbc.sql("UPDATE trips SET status = 'PUBLISHED', updated_at = now() WHERE id = ?").param(id).update();
        } catch (DataIntegrityViolationException e) {
            throw conflict("VEHICLE_BUSY", "This vehicle has another trip at that time.");
        }
        seats.create(id, plan.stream().map(seat -> new Seats.NewSeat(seat.label(), seat.ladies(), seat.closed())).toList());
        record(id, Status.DRAFT, Status.PUBLISHED, "PUBLISH", null);
        return get(id);
    }

    /** Back to a draft, to change it. Only while nobody has booked. */
    View unpublish(UUID id) {
        var trip = own(owners.currentForChange().id(), id);
        if (trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        seats.remove(id);
        release(trip, "Taken off sale");
        jdbc.sql("UPDATE trips SET status = 'DRAFT', updated_at = now() WHERE id = ?").param(id).update();
        record(id, Status.PUBLISHED, Status.DRAFT, "UNPUBLISH", null);
        return get(id);
    }

    /** Trips with passengers cannot be cancelled here until refunds exist, because their money must go back. */
    View cancel(UUID id, String reason) {
        var trip = own(owners.currentForChange().id(), id);
        if (trip.status() != Status.DRAFT && trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        seats.remove(id);
        release(trip, reason);
        jdbc.sql("UPDATE trips SET status = 'CANCELLED', updated_at = now() WHERE id = ?").param(id).update();
        record(id, trip.status(), Status.CANCELLED, "CANCEL", reason);
        return get(id);
    }

    View replaceDriver(UUID id, UUID driverId, String reason) {
        var trip = own(owners.currentForChange().id(), id);
        if (trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        var before = trips.assignments(List.of(id)).get(id);
        if (before.driverId().equals(driverId)) {
            return get(id);
        }
        jdbc.sql("UPDATE trip_assignments SET status = 'REPLACED', ended_at = now() WHERE id = ?").param(before.id()).update();
        assign(trip, driverId, "REPLACE", before.driverId(), reason);
        tell(trip, before.driverId(), false);
        log(id, "REPLACE_DRIVER", Map.of("from", before.driverId().toString(), "to", driverId.toString(), "reason", reason));
        return get(id);
    }

    private void assign(Trip trip, UUID driverId, String action, UUID previous, String reason) {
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
                    """).params(driverId, CurrentUser.id(), trip.id()).update();
        } catch (DataIntegrityViolationException e) {
            throw conflict("DRIVER_BUSY", "This driver has another trip at that time.");
        }
        remember(trip.id(), action, previous, driverId, reason);
        tell(trip, driverId, true);
    }

    private void release(Trip trip, String reason) {
        var assignment = trips.assignments(List.of(trip.id())).get(trip.id());
        if (assignment != null) {
            jdbc.sql("UPDATE trip_assignments SET status = 'RELEASED', ended_at = now() WHERE id = ?").param(assignment.id()).update();
            remember(trip.id(), "RELEASE", assignment.driverId(), null, reason);
            tell(trip, assignment.driverId(), false);
        }
    }

    private void remember(UUID tripId, String action, UUID previous, UUID next, String reason) {
        jdbc.sql("""
                INSERT INTO driver_assignment_history (trip_id, action, previous_driver_id, new_driver_id, reason, performed_by)
                VALUES (:trip, :action, :previous, :next, :reason, :user)
                """).param("trip", tripId).param("action", action).param("previous", previous, java.sql.Types.OTHER)
                .param("next", next, java.sql.Types.OTHER).param("reason", reason).param("user", CurrentUser.id()).update();
    }

    private void tell(Trip trip, UUID driverId, boolean assigned) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new TripDriverChanged(
                drivers.find(driverId).orElseThrow().userId(), assigned, names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                trip.departsAt(), vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber()));
    }

    // ---- checks

    private TripVehicle check(UUID owner, TripInput in) {
        checkTimes(in.departsAt(), in.arrivesAt());
        if (in.mode() != Mode.PRIVATE_ONLY && in.seatPrice() == null || in.mode() != Mode.SEAT_ONLY && in.wholeVehiclePrice() == null) {
            throw invalid("PRICE_MISSING", "Enter the price for a seat, for the whole van, or both, as you sell them.");
        }
        var van = vehicles.byId(List.of(in.vehicleId())).get(in.vehicleId());
        if (van == null || !van.ownerId().equals(owner)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "VEHICLE_NOT_FOUND", "There is no such vehicle.");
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
        values.put("seats", vehicles.seats(van.layoutId()).size());
        values.put("layout", van.layoutId());
        // A price that is not offered is not kept, so that nobody sells by it later.
        values.put("seatPrice", in.mode() == Mode.PRIVATE_ONLY ? null : in.seatPrice());
        values.put("wholePrice", in.mode() == Mode.SEAT_ONLY ? null : in.wholeVehiclePrice());
        values.put("transfers", in.acceptsTransfers());
        values.put("description", in.description() == null || in.description().isBlank() ? null : in.description().strip());
        return values;
    }

    private void saveStops(UUID owner, UUID tripId, TripInput in) {
        var stops = in.stops().isEmpty()
                ? List.of(new StopInput(in.fromId(), StopKind.PICKUP, in.departsAt()), new StopInput(in.toId(), StopKind.DROPOFF, in.arrivesAt()))
                : in.stops();
        for (int i = 0; i < stops.size(); i++) {
            var stop = stops.get(i);
            var place = places.usable(stop.placeId(), owner);
            jdbc.sql("INSERT INTO trip_stops (trip_id, stop_no, location_id, allows_pickup, allows_dropoff, planned_at) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(tripId, i + 1, place.id(), stop.kind() == StopKind.PICKUP, stop.kind() == StopKind.DROPOFF, time(stop.at())).update();
        }
    }

    private Trip ownDraft(UUID owner, UUID id) {
        var trip = own(owner, id);
        if (trip.status() != Status.DRAFT) {
            throw wrongStatus();
        }
        return trip;
    }

    private Trip own(UUID owner, UUID id) {
        return own(owner, trips.findForChange(id).orElseThrow(CompanyTrips::notFound));
    }

    private static Trip own(UUID owner, Trip trip) {
        if (!trip.ownerId().equals(owner)) {
            throw notFound();
        }
        return trip;
    }

    // ---- views

    private View view(Trip trip) {
        return views(List.of(trip)).getFirst();
    }

    private List<View> views(List<Trip> list) {
        var ids = list.stream().map(Trip::id).toList();
        var stops = trips.stops(ids);
        var assignments = trips.assignments(ids);
        var people = drivers.byId(assignments.values().stream().map(TripRepository.Assignment::driverId).collect(Collectors.toSet()));
        var vans = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(list.stream().flatMap(t -> List.of(t.originId(), t.destinationId()).stream()).collect(Collectors.toSet()));
        var counts = seats.counts(ids);
        var percent = list.stream().map(Trip::product).distinct()
                .collect(Collectors.toMap(product -> product, product -> pricing.commission(list.getFirst().ownerId(), product.name()).percent()));
        return list.stream().map(t -> {
            var van = vans.get(t.vehicleId());
            var assignment = assignments.get(t.id());
            var driver = assignment == null ? null : people.get(assignment.driverId());
            var count = counts.get(t.id());
            return new View(
                    t.id(), t.reference(), t.product(), t.status(), names.get(t.originId()).name(), names.get(t.destinationId()).name(), t.departsAt(),
                    t.arrivesAt(), stops.getOrDefault(t.id(), List.of()), new VehicleView(van.id(), van.registrationNumber(), van.title()),
                    driver == null ? null : new DriverView(driver.id(), driver.fullName(), driver.phone(), !assignment.status().equals("ASSIGNED")),
                    t.mode(), t.lockedMode(), t.seatPrice(), t.wholeVehiclePrice(), t.acceptsTransfers(), t.description(), t.passengerSeats(),
                    count == null ? 0 : count.booked(), count == null ? 0 : count.held(), percent.get(t.product()));
        }).toList();
    }

    private void record(UUID id, Status from, Status to, String action, String reason) {
        history.record(StatusHistory.Kind.TRIP, id, from == null ? null : from.name(), to.name(), CurrentUser.id(), reason);
        log(id, action, reason == null ? null : Map.of("reason", reason));
    }

    private void log(UUID id, String action, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "TRIP", id, null, after));
    }

    /** Short enough to read out on the phone, without letters that look alike. */
    private String reference() {
        return "TR-" + random.ints(7, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
    }

    private static ApiException wrongStatus() {
        return conflict("TRIP_STATUS_WRONG", "This is not possible in the present state of the trip.");
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
