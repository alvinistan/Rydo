package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTrackingDto.Now;
import app.marketplace.carsharing.CarTrackingDto.View;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.live.LiveSource;
import app.marketplace.common.live.LiveTickets;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.SecretBox;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.tracking.Timetable;
import app.marketplace.tracking.TrackingDto.Answer;
import app.marketplace.tracking.TrackingDto.Point;
import app.marketplace.tracking.TrackingDto.Position;
import app.marketplace.tracking.TrackingDto.Share;
import app.marketplace.tracking.TrackingDto.State;
import app.marketplace.tracking.TrackingDto.Stop;
import app.marketplace.users.Accounts;
import app.marketplace.vehicles.TripVehicles;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Where a shared car is, only while its trip is on the road, and only for its owner, its passengers and the people they send a link. */
@Service
@Transactional
class CarTracking {

    private static final String BOOKING = "car-booking";
    private static final String SHARE = "car-share";
    private static final String TRIP = "car-trip";

    /** @param key a booking, or a trip for its owner */
    private record Ride(UUID key, UUID tripId, UUID dropoffStopId) {}

    private record Last(UUID tripId, double latitude, double longitude, Float accuracyM, Instant at) {}

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Accounts accounts;
    private final SecretBox secrets;
    private final LiveTickets tickets;
    private final int everySeconds;
    private final int keepDays;
    private final String website;

    CarTracking(
            JdbcClient jdbc, CarTripRepository trips, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Accounts accounts, SecretBox secrets,
            LiveTickets tickets, @Value("${marketplace.tracking.every-seconds}") int everySeconds, @Value("${marketplace.tracking.keep-days}") int keepDays,
            @Value("${marketplace.website}") String website) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.accounts = accounts;
        this.secrets = secrets;
        this.tickets = tickets;
        this.everySeconds = everySeconds;
        this.keepDays = keepDays;
        this.website = website;
    }

    // ---- the owner, who drives

    Answer record(UUID tripId, List<Point> points) {
        // Locked, so that the trip cannot end between this check and the points.
        var trip = driven(trips.lock(tripId));
        if (trip.status() != Status.IN_PROGRESS) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_STARTED", "The location is shared only during the trip.");
        }
        var now = Instant.now();
        for (var point : points) {
            var at = now.minusMillis(point.ageMs());
            if (at.isBefore(trip.startedAt())) {
                continue;
            }
            jdbc.sql("INSERT INTO cs_locations (trip_id, recorded_at, geo, accuracy_m) VALUES (?, ?, ST_MakePoint(?, ?)::geography, ?) ON CONFLICT DO NOTHING")
                    .params(tripId, CarTripRepository.time(at), point.longitude(), point.latitude(), point.accuracyM()).update();
        }
        return new Answer(everySeconds);
    }

    @Transactional(readOnly = true)
    View ofTrip(UUID tripId) {
        driven(trips.find(tripId));
        return view(tripRides(List.of(tripId)).getFirst(), null, tickets.issue(TRIP, tripId));
    }

    private Trip driven(Optional<Trip> trip) {
        var owner = owners.current().id();
        return trip.filter(found -> found.ownerId().equals(owner)).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
    }

    // ---- the passenger

    @Transactional(readOnly = true)
    View of(UUID bookingId) {
        return view(own(bookingId), null, tickets.issue(BOOKING, bookingId));
    }

    @Transactional(readOnly = true)
    Share share(UUID bookingId) {
        own(bookingId);
        return new Share(jdbc.sql("SELECT id FROM cs_share_links WHERE booking_id = ? AND revoked_at IS NULL").param(bookingId).query(UUID.class).optional()
                .map(id -> website + "/follow-car#" + token(id)).orElse(null));
    }

    State stateOf(UUID bookingId) {
        return now(List.of(own(bookingId))).get(bookingId).state();
    }

    /** The same link again while it is open. */
    Share startSharing(UUID bookingId) {
        if (now(List.of(own(bookingId))).get(bookingId).state() == State.ENDED) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_ENDED", "This trip has ended.");
        }
        var id = UUID.randomUUID();
        jdbc.sql("INSERT INTO cs_share_links (id, booking_id, token_hash) VALUES (?, ?, ?) ON CONFLICT (booking_id) WHERE revoked_at IS NULL DO NOTHING")
                .params(id, bookingId, secrets.fingerprint(token(id))).update();
        return share(bookingId);
    }

    void stopSharing(UUID bookingId) {
        own(bookingId);
        jdbc.sql("UPDATE cs_share_links SET revoked_at = now() WHERE booking_id = ? AND revoked_at IS NULL").param(bookingId).update();
    }

    /** Can be made again only with the key of the server, so it need not be stored. */
    private String token(UUID shareId) {
        return secrets.fingerprint("car-share:" + shareId);
    }

    private Ride own(UUID bookingId) {
        var mine = jdbc.sql("SELECT EXISTS (SELECT 1 FROM cs_bookings WHERE id = ? AND passenger_id = ?)").params(bookingId, CurrentUser.id()).query(Boolean.class).single();
        return bookingRides(mine ? List.of(bookingId) : List.of()).stream().findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
    }

    // ---- family and friends

    @Transactional(readOnly = true)
    View shared(String token) {
        record Found(UUID id, UUID bookingId, UUID passengerId) {}
        var gone = new ApiException(HttpStatus.NOT_FOUND, "SHARE_NOT_FOUND", "This link does not work any more.");
        var share = jdbc.sql("""
                SELECT l.id, l.booking_id, b.passenger_id FROM cs_share_links l JOIN cs_bookings b ON b.id = l.booking_id
                WHERE l.token_hash = ? AND l.revoked_at IS NULL
                """).param(secrets.fingerprint(token)).query(Found.class).optional().orElseThrow(() -> gone);
        var ride = bookingRides(List.of(share.bookingId())).stream().findFirst().orElseThrow(() -> gone);
        var name = accounts.givenNames(List.of(share.passengerId())).get(share.passengerId());
        return view(ride, name == null || name.isBlank() ? null : firstName(name), tickets.issue(SHARE, share.id()));
    }

    /** The first word that is more than an initial. */
    private static String firstName(String fullName) {
        var words = List.of(fullName.strip().split("\\s+"));
        return words.stream().filter(word -> !word.endsWith(".") && word.codePointCount(0, word.length()) > 1).findFirst().orElse(words.getLast());
    }

    private Map<UUID, Now> nowOfShares(Set<UUID> shares) {
        record Link(UUID id, UUID bookingId) {}
        var open = jdbc.sql("SELECT id, booking_id FROM cs_share_links WHERE id IN (:ids) AND revoked_at IS NULL").param("ids", shares).query(Link.class).list();
        var now = now(bookingRides(open.stream().map(Link::bookingId).toList()));
        return open.stream().filter(link -> now.containsKey(link.bookingId())).collect(Collectors.toMap(Link::id, link -> now.get(link.bookingId())));
    }

    // ---- all of them

    /** Only of bookings that are paid. */
    private List<Ride> bookingRides(Collection<UUID> bookings) {
        return bookings.isEmpty() ? List.of() : jdbc.sql("""
                SELECT id AS key, trip_id, dropoff_stop_id FROM cs_bookings WHERE id IN (:ids) AND status IN ('CONFIRMED','COMPLETED','NO_SHOW')
                """).param("ids", bookings).query(Ride.class).list();
    }

    /** The owner drives to the last stop. */
    private List<Ride> tripRides(Collection<UUID> tripIds) {
        return jdbc.sql("SELECT DISTINCT ON (trip_id) trip_id AS key, trip_id, id AS dropoff_stop_id FROM cs_trip_stops WHERE trip_id IN (:ids) ORDER BY trip_id, stop_no DESC")
                .param("ids", tripIds).query(Ride.class).list();
    }

    private View view(Ride ride, String traveller, String ticket) {
        var trip = trips.find(ride.tripId()).orElseThrow();
        var stops = trips.stops(List.of(trip.id())).get(trip.id());
        var where = places(List.of(stops));
        var car = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        var driver = drivers.find(trip.driverId()).orElseThrow();
        return new View(
                stops.getFirst().place(), stops.getLast().place(), dropoff(stops, ride).place(), trip.departsAt(), stops.stream().map(stop -> {
                    var place = where.get(stop.place().id());
                    return new Stop(stop.place(), place.latitude(), place.longitude(), stop.at());
                }).toList(), car.title(), car.registrationNumber(), CarTripSearch.shortName(driver.fullName()), traveller, now(List.of(ride)).get(ride.key()), ticket);
    }

    private Map<UUID, Now> now(List<Ride> rides) {
        var found = trips.byId(rides.stream().map(Ride::tripId).collect(Collectors.toSet()));
        var running = found.values().stream().filter(trip -> trip.status() == Status.IN_PROGRESS).map(Trip::id).toList();
        var last = last(running);
        var stops = trips.stops(running);
        var where = places(stops.values());
        var distances = distances(running);
        var result = new HashMap<UUID, Now>();
        for (var ride : rides) {
            result.put(ride.key(), switch (found.get(ride.tripId()).status()) {
                case IN_PROGRESS -> onTheRoad(ride, stops.get(ride.tripId()), last.get(ride.tripId()), where, distances.get(ride.tripId()));
                case PUBLISHED -> Now.of(State.WAITING);
                default -> Now.of(State.ENDED);
            });
        }
        return result;
    }

    private static Now onTheRoad(Ride ride, List<CarTripDto.StopView> stops, Last last, Map<UUID, Places.Place> where, Integer metres) {
        if (last == null) {
            return Now.of(State.ON_THE_ROAD);
        }
        var planned = Timetable.plannedAt(stops.stream().map(stop -> {
            var place = where.get(stop.place().id());
            return new Timetable.Stop(place.latitude(), place.longitude(), stop.at());
        }).toList(), last.latitude(), last.longitude());
        // Nobody is told to come earlier than the timetable says.
        var minutes = (int) Math.max(0, Duration.between(planned, last.at()).toMinutes());
        var end = dropoff(stops, ride).at();
        var whole = Duration.between(stops.getFirst().at(), stops.getLast().at()).toSeconds();
        var left = Math.max(0, Duration.between(planned, end).toSeconds());
        return new Now(
                State.ON_THE_ROAD, new Position(last.latitude(), last.longitude(), last.accuracyM(), last.at()), end.plus(minutes, ChronoUnit.MINUTES), minutes,
                metres == null || whole <= 0 ? null : (int) Math.round(metres / 1000.0 * left / whole),
                stops.stream().filter(stop -> stop.at().isAfter(planned)).findFirst().map(CarTripDto.StopView::place).orElse(null));
    }

    private static CarTripDto.StopView dropoff(List<CarTripDto.StopView> stops, Ride ride) {
        return stops.stream().filter(stop -> stop.id().equals(ride.dropoffStopId())).findFirst().orElseThrow();
    }

    private Map<UUID, Places.Place> places(Collection<List<CarTripDto.StopView>> stops) {
        return places.byId(stops.stream().flatMap(List::stream).map(stop -> stop.place().id()).collect(Collectors.toSet()));
    }

    private Map<UUID, Integer> distances(List<UUID> tripIds) {
        record Way(UUID id, int distanceM) {}
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("SELECT id, distance_m FROM cs_trips WHERE id IN (:ids) AND distance_m IS NOT NULL").param("ids", tripIds)
                .query(Way.class).list().stream().collect(Collectors.toMap(Way::id, Way::distanceM));
    }

    private Map<UUID, Last> last(List<UUID> tripIds) {
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT DISTINCT ON (trip_id) trip_id, ST_Y(geo::geometry) AS latitude, ST_X(geo::geometry) AS longitude, accuracy_m, recorded_at AS at
                FROM cs_locations WHERE trip_id IN (:ids) ORDER BY trip_id, recorded_at DESC
                """).param("ids", tripIds).query(Last.class).list().stream().collect(Collectors.toMap(Last::tripId, point -> point));
    }

    @Scheduled(fixedDelay = 3_600_000, initialDelay = 165_000)
    public void removeOldPoints() {
        jdbc.sql("DELETE FROM cs_locations WHERE recorded_at < now() - make_interval(days => ?)").param(keepDays).update();
    }

    // ---- live connections

    @Transactional(readOnly = true)
    Map<UUID, Now> now(String kind, Set<UUID> ids) {
        return switch (kind) {
            case BOOKING -> now(bookingRides(ids));
            case SHARE -> nowOfShares(ids);
            default -> now(tripRides(ids));
        };
    }

    @Configuration(proxyBeanMethods = false)
    static class Live {

        private record Source(String kind, Function<Set<UUID>, Map<UUID, Now>> read) implements LiveSource {
            @Override
            public Map<UUID, Now> now(Set<UUID> ids) {
                return read.apply(ids);
            }
        }

        @Bean
        LiveSource liveCarBookings(CarTracking tracking) {
            return new Source(BOOKING, ids -> tracking.now(BOOKING, ids));
        }

        @Bean
        LiveSource liveCarShares(CarTracking tracking) {
            return new Source(SHARE, ids -> tracking.now(SHARE, ids));
        }

        @Bean
        LiveSource liveCarTrips(CarTracking tracking) {
            return new Source(TRIP, ids -> tracking.now(TRIP, ids));
        }
    }
}
