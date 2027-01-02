package app.marketplace.trips;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.trips.TripWriter.Actor;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.sql.Types;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** What moving passengers from one trip to another needs from trips. */
@Service
@Transactional(readOnly = true)
public class TripMoves {

    /** A trip that sells seats on the same route and day and takes passengers of others. */
    public record Target(
            UUID tripId, UUID ownerId, String company, String vehicle, Instant departsAt, Instant arrivesAt, int seats, int freeSeats, BigDecimal seatPrice) {}

    public record StopPair(UUID pickup, UUID dropoff) {}

    private record StopRow(UUID id, UUID locationId, boolean pickup, int stopNo) {}

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripSearch search;
    private final TripWriter writer;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final ApplicationEventPublisher events;
    private final ZoneId zone;

    TripMoves(
            JdbcClient jdbc, TripRepository trips, TripSearch search, TripWriter writer, Drivers drivers, TripVehicles vehicles, Places places,
            ApplicationEventPublisher events, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.search = search;
        this.writer = writer;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.events = events;
        this.zone = properties.timeZone();
    }

    /** The trips that this one's passengers could travel on instead, the earliest first. */
    public List<Target> targets(UUID tripId) {
        var from = trips.find(tripId).orElseThrow();
        var day = LocalDate.ofInstant(from.departsAt(), zone);
        var found = jdbc.sql(TripRepository.SELECT + """
                WHERE t.status = 'PUBLISHED' AND t.product_type <> 'PRIVATE_HIRE' AND t.accepts_transfers AND t.id <> :trip
                  AND t.origin_id = :origin AND t.destination_id = :destination AND t.departs_at > now()
                  AND t.departs_at >= :start AND t.departs_at < :end ORDER BY t.departs_at, t.id
                """).param("trip", tripId).param("origin", from.originId()).param("destination", from.destinationId())
                .param("start", day.atStartOfDay(zone).toOffsetDateTime()).param("end", day.plusDays(1).atStartOfDay(zone).toOffsetDateTime())
                .query(Trip.class).list();
        return onSale(found);
    }

    /**
     * Trips with free seats on the same route on any date, for a passenger who wants to travel another time. The earliest first.
     *
     * @param day null for the next dates
     */
    public List<Target> laterTrips(UUID tripId, LocalDate day) {
        var from = trips.find(tripId).orElseThrow();
        var start = day == null ? null : day.atStartOfDay(zone).toOffsetDateTime();
        var found = jdbc.sql(TripRepository.SELECT + """
                WHERE t.status = 'PUBLISHED' AND t.product_type <> 'PRIVATE_HIRE' AND t.id <> :trip
                  AND t.origin_id = :origin AND t.destination_id = :destination AND t.departs_at > now()
                  AND (:start::timestamptz IS NULL OR t.departs_at >= :start AND t.departs_at < :end) ORDER BY t.departs_at, t.id LIMIT 60
                """).param("trip", tripId).param("origin", from.originId()).param("destination", from.destinationId())
                .param("start", start, Types.TIMESTAMP_WITH_TIMEZONE).param("end", day == null ? null : day.plusDays(1).atStartOfDay(zone).toOffsetDateTime(), Types.TIMESTAMP_WITH_TIMEZONE)
                .query(Trip.class).list();
        return onSale(found);
    }

    public boolean sameRoute(UUID one, UUID other) {
        var first = trips.find(one).orElseThrow();
        return trips.find(other).filter(trip -> trip.originId().equals(first.originId()) && trip.destinationId().equals(first.destinationId())).isPresent();
    }

    private List<Target> onSale(List<Trip> found) {
        var offers = search.onSale(found.stream().map(Trip::id).toList());
        return found.stream().filter(trip -> offers.containsKey(trip.id()) && offers.get(trip.id()).seatPrice() != null).map(trip -> {
            var offer = offers.get(trip.id());
            return new Target(
                    trip.id(), trip.ownerId(), offer.company(), offer.vehicle(), trip.departsAt(), trip.arrivesAt(), offer.seats(), offer.freeSeats(),
                    offer.seatPrice());
        }).toList();
    }

    /** Trips on sale with passengers in single seats. The one with the fewest seats sold comes first. */
    public List<UUID> withFewPassengers() {
        return jdbc.sql("""
                SELECT t.id FROM trips t JOIN trip_seats s ON s.trip_id = t.id AND s.state = 'BOOKED'
                WHERE t.status = 'PUBLISHED' AND t.product_type <> 'PRIVATE_HIRE' AND t.locked_mode = 'SEAT_ONLY' AND t.departs_at > now()
                GROUP BY t.id ORDER BY count(*), t.departs_at LIMIT 100
                """).query(UUID.class).list();
    }

    /** Always in the same order, so that two moves in opposite directions cannot block each other. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void lock(UUID one, UUID other) {
        jdbc.sql("SELECT id FROM trips WHERE id IN (?, ?) ORDER BY id FOR UPDATE").params(one, other).query(UUID.class).list();
    }

    /** The same places on another trip. A trip that does not stop there is joined where it starts or left where it ends. */
    public StopPair sameStops(UUID pickup, UUID dropoff, UUID toTrip) {
        var before = jdbc.sql("SELECT id, location_id, allows_pickup AS pickup, stop_no FROM trip_stops WHERE id IN (?, ?)").params(pickup, dropoff)
                .query(StopRow.class).list().stream().collect(Collectors.toMap(StopRow::id, stop -> stop));
        var stops = jdbc.sql("SELECT id, location_id, allows_pickup AS pickup, stop_no FROM trip_stops WHERE trip_id = ? ORDER BY stop_no").param(toTrip)
                .query(StopRow.class).list();
        var on = at(stops, before.get(pickup), true).orElse(stops.getFirst());
        var off = at(stops, before.get(dropoff), false).filter(stop -> stop.stopNo() > on.stopNo()).orElse(stops.getLast());
        return new StopPair(on.id(), off.id());
    }

    private static Optional<StopRow> at(List<StopRow> stops, StopRow wanted, boolean pickup) {
        return stops.stream().filter(stop -> stop.pickup() == pickup && stop.locationId().equals(wanted.locationId())).findFirst();
    }

    /** Ends a trip whose passengers were all moved, so that its van and driver are free. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void closeEmpty(UUID tripId, String reason) {
        var trip = trips.findForChange(tripId).orElseThrow();
        writer.closeEmpty(trip, reason, Actor.current()).ifPresent(driver -> {
            var names = places.byId(Set.of(trip.originId(), trip.destinationId()));
            events.publishEvent(new TripDriverChanged(
                    drivers.find(driver).orElseThrow().userId(), false, 1, trip.id(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                    trip.departsAt(), vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber()));
        });
    }
}
