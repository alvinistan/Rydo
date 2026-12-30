package app.marketplace.trips;

import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.StopKind;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** What bookings need to know about trips. */
@Service
@Transactional(readOnly = true)
public class TripSales {

    /** @param order in the order of travel */
    public record Stop(UUID id, Places.Name place, boolean pickup, int order, Instant at) {}

    /** A trip that sells single seats at this moment. */
    public record Sale(UUID tripId, UUID ownerId, String product, BigDecimal seatPrice, Instant departsAt, List<Stop> stops) {}

    /** What a passenger with a booking sees of the trip. */
    public record Summary(
            UUID id, UUID ownerId, String product, String status, String company, String vehicle, String registrationNumber, String driver,
            Places.Name from, Places.Name to, Instant departsAt, Instant arrivesAt, List<Stop> stops) {

        /** For example "Colombo - Jaffna". Notifications may not use the module of places. */
        public String route(String language) {
            return TripDriverChanged.name(from, language) + " - " + TripDriverChanged.name(to, language);
        }
    }

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripSearch search;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;

    TripSales(
            JdbcClient jdbc, TripRepository trips, TripSearch search, Owners owners, Drivers drivers, TripVehicles vehicles, Places places) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.search = search;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
    }

    /** Refuses a trip that is not on sale, and keeps the company from changing it until the transaction ends. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Sale seats(UUID tripId) {
        jdbc.sql("SELECT 1 FROM trips WHERE id = ? FOR SHARE").param(tripId).query(Integer.class).optional();
        var offer = search.detail(tripId).offer();
        var trip = trips.find(tripId).orElseThrow();
        if (offer.seatPrice() == null || trip.lockedMode() == Mode.PRIVATE_ONLY) {
            throw new ApiException(HttpStatus.CONFLICT, "SEATS_NOT_SOLD", "This trip does not sell single seats.");
        }
        return new Sale(tripId, trip.ownerId(), trip.product().name(), trip.seatPrice(), trip.departsAt(), stops(List.of(tripId)).get(tripId));
    }

    /** Before a booking is confirmed, so that confirmations and changes of one trip wait for each other. */
    @Transactional(propagation = Propagation.MANDATORY)
    public boolean stillRuns(UUID tripId) {
        return trips.findForChange(tripId).filter(trip -> trip.status() == TripDto.Status.PUBLISHED && trip.departsAt().isAfter(Instant.now())).isPresent();
    }

    public Map<UUID, Summary> summaries(Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        var found = jdbc.sql(TripRepository.SELECT + "WHERE t.id IN (:ids)").param("ids", ids).query(Trip.class).list();
        var stops = stops(ids);
        var assignments = trips.assignments(ids);
        var people = drivers.byId(assignments.values().stream().map(TripRepository.Assignment::driverId).collect(Collectors.toSet()));
        var companies = owners.names(found.stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var vans = vehicles.byId(found.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(found.stream().flatMap(t -> List.of(t.originId(), t.destinationId()).stream()).collect(Collectors.toSet()));
        return found.stream().collect(Collectors.toMap(Trip::id, t -> {
            var van = vans.get(t.vehicleId());
            var assignment = assignments.get(t.id());
            return new Summary(
                    t.id(), t.ownerId(), t.product().name(), t.status().name(), companies.get(t.ownerId()), van.title(), van.registrationNumber(),
                    assignment == null ? null : people.get(assignment.driverId()).fullName(), names.get(t.originId()).name(),
                    names.get(t.destinationId()).name(), t.departsAt(), t.arrivesAt(), stops.getOrDefault(t.id(), List.of()));
        }));
    }

    private Map<UUID, List<Stop>> stops(Collection<UUID> ids) {
        return trips.stops(ids).entrySet().stream().collect(Collectors.toMap(Map.Entry::getKey, entry -> IntStream.range(0, entry.getValue().size())
                .mapToObj(i -> {
                    var stop = entry.getValue().get(i);
                    return new Stop(stop.id(), stop.place(), stop.kind() == StopKind.PICKUP, i, stop.at());
                }).toList()));
    }
}
