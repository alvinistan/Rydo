package app.marketplace.trips;

import static app.marketplace.trips.TripRepository.time;

import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.trips.TripDto.DriverProblem;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripDto.VanProblem;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.trips.TripWriter.Actor;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Trips for one group that hires the whole van. A seat trip of the same van without customers pauses while the group pays.
 * It goes back on sale if the money does not come, and is withdrawn when it does.
 */
@Service
@Transactional
public class HireTrips {

    private static final String PAUSED = "The van is being hired";

    public record Driver(UUID id, String fullName, String role) {}

    /** A seat trip without customers that would have to give way. */
    public record SeatTrip(UUID id, Places.Name from, Places.Name to, Instant departsAt) {}

    /** A van that can make the journey, with the drivers who can drive it. The usual driver comes first. */
    public record Van(UUID id, String registrationNumber, String title, int seats, boolean airConditioned, BigDecimal commissionPercent,
            List<Driver> drivers, List<SeatTrip> givesWay) {}

    public record Hire(
            UUID ownerId, UUID vehicleId, UUID driverId, UUID fromId, UUID toId, Instant departsAt, Instant arrivesAt, BigDecimal price, String note) {}

    private record Taken(UUID resourceId, UUID tripId) {}

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripWriter writer;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Seats seats;
    private final StatusHistory history;
    private final ApplicationEventPublisher events;

    HireTrips(
            JdbcClient jdbc, TripRepository trips, TripWriter writer, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Seats seats,
            StatusHistory history, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.seats = seats;
        this.history = history;
        this.events = events;
    }

    /** The vans of the company that are free then, or that only have a seat trip without customers. */
    @Transactional(readOnly = true)
    public List<Van> vans(UUID owner, Instant departsAt, Instant arrivesAt) {
        var until = arrivesAt.plus(TripWriter.TURNAROUND);
        var taken = jdbc.sql("SELECT resource_id, trip_id FROM occupancies WHERE period && tstzrange(?, ?)").params(time(departsAt), time(until))
                .query(Taken.class).list();
        var known = vehicles.ofOwner(owner).stream().collect(Collectors.toMap(TripVehicles.TripVehicle::id, van -> van));
        return writer.vans(owner, Product.PRIVATE_HIRE, departsAt, arrivesAt).stream().filter(van -> van.problem() == null || van.problem() == VanProblem.BUSY)
                .flatMap(van -> {
                    var gives = unsold(van.id(), departsAt, until, "");
                    var ids = gives.stream().map(Trip::id).collect(Collectors.toSet());
                    if (!ids.containsAll(tripsOf(taken, van.id()))) {
                        return Stream.empty();
                    }
                    var free = van.drivers().stream()
                            .filter(d -> d.problem() == null || d.problem() == DriverProblem.BUSY && ids.containsAll(tripsOf(taken, d.id())))
                            .map(d -> new Driver(d.id(), d.fullName(), d.role())).toList();
                    return Stream.of(new Van(
                            van.id(), van.registrationNumber(), van.title(), van.seats(), known.get(van.id()).airConditioned(), van.commissionPercent(), free,
                            gives.stream().map(this::seatTrip).toList()));
                }).filter(van -> !van.drivers().isEmpty()).toList();
    }

    /** Reserves the van and the driver for a group that is about to pay. */
    public UUID reserve(Hire hire) {
        var owner = owners.find(hire.ownerId()).orElseThrow();
        var actor = new Actor(owner.userId(), true);
        var gives = unsold(hire.vehicleId(), hire.departsAt(), hire.arrivesAt().plus(TripWriter.TURNAROUND), " FOR UPDATE OF t");
        var id = writer.create(owner.id(), Product.PRIVATE_HIRE, null, new TripInput(
                hire.fromId(), hire.toId(), hire.departsAt(), hire.arrivesAt(), List.of(), hire.vehicleId(), Mode.PRIVATE_ONLY, null, hire.price(), false,
                hire.note(), null), actor);
        for (var trip : gives) {
            jdbc.sql("UPDATE trips SET status = 'PAUSED', paused_for_trip_id = ?, updated_at = now() WHERE id = ?").params(id, trip.id()).update();
            jdbc.sql("UPDATE trip_assignments SET status = 'PAUSED' WHERE trip_id = ? AND status IN ('ASSIGNED','ACKNOWLEDGED')").param(trip.id()).update();
            history.record(StatusHistory.Kind.TRIP, trip.id(), trip.status().name(), Status.PAUSED.name(), null, PAUSED);
        }
        writer.sell(owner, trips.findForChange(id).orElseThrow(), hire.driverId(), actor);
        return id;
    }

    /** The group has paid. The seat trips that gave way end for good. */
    public void paid(UUID tripId) {
        var hire = trips.findForChange(tripId).orElseThrow();
        for (var trip : waitingFor(tripId)) {
            withdraw(trip, "The van was hired").forEach(driver -> {
                if (!driver.equals(trips.assignments(List.of(tripId)).get(tripId).driverId())) {
                    tell(trip, driver, false);
                }
            });
        }
        tell(hire, trips.assignments(List.of(tripId)).get(tripId).driverId(), true);
    }

    /** The group cancelled after paying. The van and the driver are free again; the seat trips that gave way stay ended. */
    public void cancelled(UUID tripId) {
        var hire = trips.findForChange(tripId).orElseThrow();
        withdraw(hire, "The passenger cancelled").forEach(driver -> tell(hire, driver, false));
    }

    /** The money did not come. The van is free again and its seat trips go back on sale. */
    public void givenUp(UUID tripId) {
        var hire = trips.findForChange(tripId).orElseThrow();
        if (hire.status() != Status.PUBLISHED) {
            return;
        }
        withdraw(hire, "Not paid");
        for (var trip : waitingFor(tripId)) {
            if (!resume(trip)) {
                withdraw(trip, "The van or the driver got another trip").forEach(driver -> tell(trip, driver, false));
            }
        }
    }

    // ----

    private boolean resume(Trip trip) {
        if (!trip.departsAt().isAfter(Instant.now())) {
            return false;
        }
        jdbc.sql("SAVEPOINT resume_trip").update();
        try {
            jdbc.sql("""
                    UPDATE trip_assignments SET status = CASE WHEN acknowledged_at IS NULL THEN 'ASSIGNED' ELSE 'ACKNOWLEDGED' END
                    WHERE trip_id = ? AND status = 'PAUSED'
                    """).param(trip.id()).update();
            jdbc.sql("UPDATE trips SET status = 'PUBLISHED', paused_for_trip_id = NULL, updated_at = now() WHERE id = ?").param(trip.id()).update();
        } catch (DataIntegrityViolationException e) {
            jdbc.sql("ROLLBACK TO SAVEPOINT resume_trip").update();
            return false;
        }
        history.record(StatusHistory.Kind.TRIP, trip.id(), Status.PAUSED.name(), Status.PUBLISHED.name(), null, "The hire was not paid");
        return true;
    }

    /** @return the driver who had the trip, if any */
    private List<UUID> withdraw(Trip trip, String reason) {
        var actor = new Actor(owners.find(trip.ownerId()).orElseThrow().userId(), true);
        seats.clear(trip.id());
        var driver = jdbc.sql("""
                UPDATE trip_assignments SET status = 'RELEASED', ended_at = now()
                WHERE trip_id = ? AND status IN ('ASSIGNED','ACKNOWLEDGED','PAUSED') RETURNING driver_id
                """).param(trip.id()).query(UUID.class).list();
        writer.move(trip, Status.WITHDRAWN, "WITHDRAW", reason, actor);
        return driver;
    }

    private List<Trip> waitingFor(UUID hireId) {
        return jdbc.sql(TripRepository.SELECT + "WHERE t.paused_for_trip_id = ? AND t.status = 'PAUSED' ORDER BY t.id FOR UPDATE OF t").param(hireId)
                .query(Trip.class).list();
    }

    /** Seat trips of the van in this period on which nobody has a seat or is paying for one. */
    private List<Trip> unsold(UUID vehicleId, Instant from, Instant until, String lock) {
        var found = jdbc.sql(TripRepository.SELECT + """
                WHERE t.vehicle_id = ? AND t.status = 'PUBLISHED' AND t.product_type <> 'PRIVATE_HIRE' AND t.occupied && tstzrange(?, ?) ORDER BY t.id
                """ + lock).params(vehicleId, time(from), time(until)).query(Trip.class).list();
        var counts = seats.counts(found.stream().map(Trip::id).toList());
        var sold = found.stream().filter(trip -> !counts.get(trip.id()).untouched()).findFirst();
        if (sold.isPresent() && !lock.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "VEHICLE_BUSY", "This vehicle has another trip at that time.");
        }
        return found.stream().filter(trip -> counts.get(trip.id()).untouched()).toList();
    }

    private static Set<UUID> tripsOf(List<Taken> taken, UUID resource) {
        return taken.stream().filter(row -> row.resourceId().equals(resource)).map(Taken::tripId).collect(Collectors.toSet());
    }

    private SeatTrip seatTrip(Trip trip) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        return new SeatTrip(trip.id(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(), trip.departsAt());
    }

    private void tell(Trip trip, UUID driverId, boolean assigned) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new TripDriverChanged(
                drivers.find(driverId).orElseThrow().userId(), assigned, 1, trip.id(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                trip.departsAt(), vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber()));
    }
}
