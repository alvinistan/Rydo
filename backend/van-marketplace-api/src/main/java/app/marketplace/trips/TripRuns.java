package app.marketplace.trips;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.trips.TripDto.DriverTrip;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.VehicleView;
import app.marketplace.trips.TripRepository.Assignment;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.trips.TripWriter.Actor;
import app.marketplace.vehicles.TripVehicles;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Starting and finishing a trip, by its driver or by the company. The company is paid only for a finished trip, so a trip that nobody
 * finished in time can still be started and finished later.
 */
@Service
@Transactional
class TripRuns {

    /** Not earlier, because until then a passenger who was moved to this trip can still say no. */
    private static final Duration EARLIEST = Duration.ofHours(1);

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripWriter writer;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Seats seats;

    TripRuns(
            JdbcClient jdbc, TripRepository trips, TripWriter writer, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Seats seats) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.seats = seats;
    }

    static Instant startsFrom(Trip trip) {
        return trip.departsAt().minus(EARLIEST);
    }

    // ---- the company

    void startOwn(UUID id) {
        start(own(id), Actor.current());
    }

    void completeOwn(UUID id) {
        complete(own(id), Actor.current());
    }

    private Trip own(UUID id) {
        var owner = owners.currentForChange().id();
        return trips.findForChange(id).filter(trip -> trip.ownerId().equals(owner)).orElseThrow(TripRuns::notFound);
    }

    // ---- the driver

    /** Trips of the last 90 days and all that are planned, for every company that this person drives for. */
    @Transactional(readOnly = true)
    List<DriverTrip> list() {
        return views(jdbc.sql(TripRepository.SELECT + """
                JOIN trip_assignments a ON a.trip_id = t.id AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP','COMPLETED')
                WHERE a.driver_id IN (:drivers) AND t.status IN ('PUBLISHED','IN_PROGRESS','COMPLETED') AND t.departs_at > now() - interval '90 days'
                ORDER BY t.departs_at
                """).param("drivers", me()).query(Trip.class).list());
    }

    @Transactional(readOnly = true)
    DriverTrip get(UUID id) {
        return views(List.of(driven(id, false))).getFirst();
    }

    DriverTrip acknowledge(UUID id) {
        var trip = driven(id, true);
        if (trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        jdbc.sql("UPDATE trip_assignments SET status = 'ACKNOWLEDGED', acknowledged_at = now() WHERE trip_id = ? AND status = 'ASSIGNED'").param(id).update();
        return get(id);
    }

    DriverTrip start(UUID id) {
        start(driven(id, true), Actor.currentDriver());
        return get(id);
    }

    DriverTrip complete(UUID id) {
        complete(driven(id, true), Actor.currentDriver());
        return get(id);
    }

    /** A trip of another driver looks the same as one that does not exist. */
    private Trip driven(UUID id, boolean change) {
        var trip = (change ? trips.findForChange(id) : trips.find(id)).orElseThrow(TripRuns::notFound);
        var assignment = trips.assignments(List.of(id)).get(id);
        if (assignment == null || assignment.status().equals("PAUSED") || !me().contains(assignment.driverId())) {
            throw notFound();
        }
        return trip;
    }

    private List<UUID> me() {
        var own = drivers.ofUser(CurrentUser.id());
        if (own.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NOT_A_DRIVER", "This account does not drive for a company.");
        }
        return own.stream().map(Drivers.Driver::id).toList();
    }

    // ---- both

    private void start(Trip trip, Actor actor) {
        if (trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        if (Instant.now().isBefore(startsFrom(trip))) {
            throw conflict("TOO_EARLY_TO_START", "A trip can be started from one hour before its departure.");
        }
        var count = seats.counts(List.of(trip.id())).get(trip.id());
        if (count == null || count.booked() == 0) {
            throw conflict("TRIP_HAS_NO_PASSENGERS", "Nobody has booked this trip.");
        }
        try {
            jdbc.sql("UPDATE trip_assignments SET status = 'ON_TRIP' WHERE trip_id = ? AND status IN ('ASSIGNED','ACKNOWLEDGED')").param(trip.id()).update();
            writer.move(trip, Status.IN_PROGRESS, "START", null, actor);
        } catch (DataIntegrityViolationException e) {
            throw conflict("TRIP_CANNOT_START", "The van or the driver is on another trip, or may not drive any more.");
        }
    }

    private void complete(Trip trip, Actor actor) {
        if (trip.status() != Status.IN_PROGRESS) {
            throw wrongStatus();
        }
        if (Instant.now().isBefore(trip.departsAt())) {
            throw conflict("TOO_EARLY_TO_FINISH", "A trip cannot be finished before its departure.");
        }
        jdbc.sql("UPDATE trip_assignments SET status = 'COMPLETED', ended_at = now() WHERE trip_id = ? AND status = 'ON_TRIP'").param(trip.id()).update();
        writer.move(trip, Status.COMPLETED, "COMPLETE", null, actor);
    }

    private List<DriverTrip> views(List<Trip> list) {
        var ids = list.stream().map(Trip::id).toList();
        var stops = trips.stops(ids);
        var assignments = trips.assignments(ids);
        var companies = owners.names(list.stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var vans = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(list.stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        var counts = seats.counts(ids);
        return list.stream().map(t -> {
            var van = vans.get(t.vehicleId());
            var count = counts.get(t.id());
            Assignment assignment = assignments.get(t.id());
            return new DriverTrip(
                    t.id(), t.reference(), t.status(), companies.get(t.ownerId()), new VehicleView(van.id(), van.registrationNumber(), van.title()),
                    names.get(t.originId()).name(), names.get(t.destinationId()).name(), t.departsAt(), t.arrivesAt(), stops.getOrDefault(t.id(), List.of()),
                    count == null ? t.openSeats() : count.total(), count == null ? 0 : count.booked(), assignment != null && !assignment.status().equals("ASSIGNED"), startsFrom(t),
                    t.startedAt(), t.completedAt());
        }).toList();
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException wrongStatus() {
        return conflict("TRIP_STATUS_WRONG", "This is not possible in the present state of the trip.");
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
    }
}
