package app.marketplace.tracking;

import app.marketplace.bookings.Bookings;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.live.LiveTickets;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.SecretBox;
import app.marketplace.locations.Places;
import app.marketplace.tracking.TrackingDto.Answer;
import app.marketplace.tracking.TrackingDto.Now;
import app.marketplace.tracking.TrackingDto.Point;
import app.marketplace.tracking.TrackingDto.Position;
import app.marketplace.tracking.TrackingDto.Share;
import app.marketplace.tracking.TrackingDto.State;
import app.marketplace.tracking.TrackingDto.Stop;
import app.marketplace.tracking.TrackingDto.View;
import app.marketplace.trips.TripSales;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Where a van is, only while its trip is on the road, and only for its passengers and the people they send a link. */
@Service
@Transactional
class Tracking {

    private record Last(UUID tripId, double latitude, double longitude, Float accuracyM, Instant at) {}

    private final JdbcClient jdbc;
    private final TripSales trips;
    private final Bookings bookings;
    private final Places places;
    private final SecretBox secrets;
    private final LiveTickets tickets;
    private final int everySeconds;
    private final int keepDays;
    private final String website;

    Tracking(
            JdbcClient jdbc, TripSales trips, Bookings bookings, Places places, SecretBox secrets, LiveTickets tickets,
            @Value("${marketplace.tracking.every-seconds}") int everySeconds, @Value("${marketplace.tracking.keep-days}") int keepDays,
            @Value("${marketplace.website}") String website) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.bookings = bookings;
        this.places = places;
        this.secrets = secrets;
        this.tickets = tickets;
        this.everySeconds = everySeconds;
        this.keepDays = keepDays;
        this.website = website;
    }

    // ---- the driver

    Answer record(UUID tripId, List<Point> points) {
        var run = trips.run(tripId, CurrentUser.id());
        var now = Instant.now();
        for (var point : points) {
            var at = now.minusMillis(point.ageMs());
            if (at.isBefore(run.startedAt())) {
                continue;
            }
            jdbc.sql("""
                    INSERT INTO driver_locations (trip_id, recorded_at, assignment_id, geo, accuracy_m)
                    VALUES (?, ?, ?, ST_MakePoint(?, ?)::geography, ?) ON CONFLICT DO NOTHING
                    """).params(tripId, at.atOffset(ZoneOffset.UTC), run.assignmentId(), point.longitude(), point.latitude(), point.accuracyM()).update();
        }
        return new Answer(everySeconds);
    }

    // ---- the passenger

    @Transactional(readOnly = true)
    View of(UUID bookingId) {
        own(bookingId);
        return view(bookingId, tickets.issue(LiveVans.BOOKING, bookingId));
    }

    @Transactional(readOnly = true)
    Share share(UUID bookingId) {
        own(bookingId);
        return new Share(open(bookingId).map(this::link).orElse(null));
    }

    /** The same link again while it is open. */
    Share startSharing(UUID bookingId) {
        own(bookingId);
        if (now(List.of(bookingId)).get(bookingId).state() == State.ENDED) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_ENDED", "This trip has ended.");
        }
        var id = UUID.randomUUID();
        jdbc.sql("INSERT INTO trip_shares (id, booking_id, token_hash) VALUES (?, ?, ?) ON CONFLICT (booking_id) WHERE revoked_at IS NULL DO NOTHING")
                .params(id, bookingId, secrets.fingerprint(token(id))).update();
        return share(bookingId);
    }

    void stopSharing(UUID bookingId) {
        own(bookingId);
        jdbc.sql("UPDATE trip_shares SET revoked_at = now() WHERE booking_id = ? AND revoked_at IS NULL").param(bookingId).update();
    }

    private Optional<UUID> open(UUID bookingId) {
        return jdbc.sql("SELECT id FROM trip_shares WHERE booking_id = ? AND revoked_at IS NULL").param(bookingId).query(UUID.class).optional();
    }

    /** Behind the #, so that the token is never sent to a web server or written to its log. */
    private String link(UUID shareId) {
        return website + "/follow#" + token(shareId);
    }

    /** Can be made again only with the key of the server, so it need not be stored. */
    private String token(UUID shareId) {
        return secrets.fingerprint("share:" + shareId);
    }

    private void own(UUID bookingId) {
        if (!bookings.isOwn(bookingId) || !bookings.rides(List.of(bookingId)).containsKey(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
    }

    // ---- family and friends

    @Transactional(readOnly = true)
    View shared(String token) {
        record Found(UUID id, UUID bookingId) {}
        var share = jdbc.sql("SELECT id, booking_id FROM trip_shares WHERE token_hash = ? AND revoked_at IS NULL").param(secrets.fingerprint(token)).query(Found.class).optional()
                .filter(one -> bookings.rides(List.of(one.bookingId())).containsKey(one.bookingId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "SHARE_NOT_FOUND", "This link does not work any more."));
        return view(share.bookingId(), tickets.issue(LiveVans.SHARE, share.id()));
    }

    /** The bookings behind these links, without those that were stopped. */
    @Transactional(readOnly = true)
    Map<UUID, UUID> bookingsOf(Collection<UUID> shares) {
        return jdbc.sql("SELECT id, booking_id FROM trip_shares WHERE id IN (:ids) AND revoked_at IS NULL").param("ids", shares)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getObject("booking_id", UUID.class))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    // ---- both

    private View view(UUID bookingId, String ticket) {
        var ride = bookings.rides(List.of(bookingId)).get(bookingId);
        var trip = trips.summaries(List.of(ride.tripId())).get(ride.tripId());
        var where = places(List.of(trip));
        var dropoff = trip.stops().stream().filter(stop -> stop.id().equals(ride.dropoffStopId())).findFirst().orElseThrow();
        return new View(
                trip.from(), trip.to(), dropoff.place(), trip.departsAt(), trip.stops().stream().map(stop -> {
                    var place = where.get(stop.place().id());
                    return new Stop(stop.place(), place.latitude(), place.longitude(), stop.at());
                }).toList(), trip.company(), trip.vehicle(), trip.registrationNumber(), trip.driver(), now(List.of(bookingId)).get(bookingId), ticket);
    }

    /** Only of bookings that travel. */
    @Transactional(readOnly = true)
    Map<UUID, Now> now(Collection<UUID> bookingIds) {
        var rides = bookings.rides(bookingIds);
        var found = trips.summaries(rides.values().stream().map(Bookings.Ride::tripId).collect(Collectors.toSet()));
        var running = found.values().stream().filter(trip -> trip.status().equals("IN_PROGRESS")).toList();
        var last = last(running.stream().map(TripSales.Summary::id).toList());
        var where = places(running);
        var result = new HashMap<UUID, Now>();
        rides.forEach((id, ride) -> {
            var trip = found.get(ride.tripId());
            result.put(id, switch (trip.status()) {
                case "IN_PROGRESS" -> onTheRoad(trip, ride, last.get(trip.id()), where);
                case "PUBLISHED" -> new Now(State.WAITING, null, null, null);
                default -> new Now(State.ENDED, null, null, null);
            });
        });
        return result;
    }

    private static Now onTheRoad(TripSales.Summary trip, Bookings.Ride ride, Last last, Map<UUID, Places.Place> where) {
        if (last == null) {
            return new Now(State.ON_THE_ROAD, null, null, null);
        }
        var timetable = trip.stops().stream().map(stop -> {
            var place = where.get(stop.place().id());
            return new Timetable.Stop(place.latitude(), place.longitude(), stop.at());
        }).toList();
        // Nobody is told to come earlier than the timetable says.
        var late = Duration.between(Timetable.plannedAt(timetable, last.latitude(), last.longitude()), last.at()).toMinutes();
        var minutes = (int) Math.max(0, late);
        var planned = trip.stops().stream().filter(stop -> stop.id().equals(ride.dropoffStopId())).findFirst().orElseThrow().at();
        return new Now(
                State.ON_THE_ROAD, new Position(last.latitude(), last.longitude(), last.accuracyM(), last.at()), planned.plus(minutes, ChronoUnit.MINUTES), minutes);
    }

    private Map<UUID, Places.Place> places(Collection<TripSales.Summary> found) {
        return places.byId(found.stream().flatMap(trip -> trip.stops().stream()).map(stop -> stop.place().id()).collect(Collectors.toSet()));
    }

    private Map<UUID, Last> last(List<UUID> tripIds) {
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT DISTINCT ON (trip_id) trip_id, ST_Y(geo::geometry) AS latitude, ST_X(geo::geometry) AS longitude, accuracy_m, recorded_at AS at
                FROM driver_locations WHERE trip_id IN (:ids) ORDER BY trip_id, recorded_at DESC
                """).param("ids", tripIds).query(Last.class).list().stream().collect(Collectors.toMap(Last::tripId, point -> point));
    }

    @Scheduled(fixedDelay = 3_600_000, initialDelay = 150_000)
    public void removeOld() {
        jdbc.sql("DELETE FROM driver_locations WHERE recorded_at < now() - make_interval(days => ?)").param(keepDays).update();
    }
}
