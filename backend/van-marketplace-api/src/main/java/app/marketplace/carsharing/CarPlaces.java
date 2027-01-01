package app.marketplace.carsharing;

import static app.marketplace.carsharing.CarTripRepository.time;

import app.marketplace.carsharing.CarPlaceDto.Input;
import app.marketplace.carsharing.CarPlaceDto.Status;
import app.marketplace.carsharing.CarPlaceDto.View;
import app.marketplace.carsharing.CarTripDto.StopView;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.locations.Places.Place;
import app.marketplace.owners.Owners;
import app.marketplace.routes.Routes;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Other places to get on or off. A passenger asks before booking, and when the owner agrees the place becomes a stop of the
 * trip, which anybody can book. The times of the other stops stay, because passengers have booked them.
 */
@Service
@Transactional
class CarPlaces {

    private static final int MOST_FOR_A_TRIP = 3;
    private static final int MOST_STOPS = 22;

    private record Row(
            UUID id, UUID tripId, UUID passengerId, UUID locationId, boolean pickup, int extraM, int extraMinutes, Status status, Instant createdAt) {}

    /** Where a new stop goes: after this many stops, at this time. */
    private record Way(int after, int extraM, int extraMinutes, Instant at) {}

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTripSearch search;
    private final Places places;
    private final Routes routes;
    private final Owners owners;
    private final Drivers drivers;
    private final CarPeople people;
    private final ApplicationEventPublisher events;

    CarPlaces(
            JdbcClient jdbc, CarTripRepository trips, CarTripSearch search, Places places, Routes routes, Owners owners, Drivers drivers, CarPeople people,
            ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.search = search;
        this.places = places;
        this.routes = routes;
        this.owners = owners;
        this.drivers = drivers;
        this.people = people;
        this.events = events;
    }

    // ---- the passenger

    @Transactional(readOnly = true)
    List<View> mine(UUID tripId) {
        search.detail(tripId);
        return views(tripId, jdbc.sql("SELECT * FROM cs_place_requests WHERE trip_id = ? AND passenger_id = ? ORDER BY created_at").params(tripId, CurrentUser.id())
                .query(Row.class).list(), false);
    }

    List<View> ask(UUID tripId, Input in) {
        var me = CurrentUser.id();
        var trip = trips.lock(tripId).orElseThrow(CarPlaces::notOnSale);
        search.detail(tripId);
        var owner = owners.find(trip.ownerId()).orElseThrow().userId();
        if (me.equals(owner) || me.equals(drivers.find(trip.driverId()).orElseThrow().userId())) {
            throw conflict("OWN_TRIP", "This is your own car.");
        }
        var earlier = jdbc.sql("SELECT * FROM cs_place_requests WHERE trip_id = ? AND passenger_id = ?").params(tripId, me).query(Row.class).list();
        if (earlier.stream().anyMatch(row -> row.locationId().equals(in.placeId()) && row.pickup() == in.pickup())) {
            throw conflict("PLACE_ASKED", "You have already asked for this place.");
        }
        if (earlier.size() >= MOST_FOR_A_TRIP) {
            throw conflict("TOO_MANY_PLACES", "You can ask for three places on one trip.");
        }
        var place = places.usable(in.placeId());
        var way = way(trip, place, in.pickup());
        if (way.extraM() + detours(tripId) > trip.detourKm() * 1000) {
            throw conflict("PLACE_TOO_FAR", "This place is too far from the way of the car.");
        }
        jdbc.sql("INSERT INTO cs_place_requests (trip_id, passenger_id, location_id, pickup, extra_m, extra_minutes) VALUES (?, ?, ?, ?, ?, ?)")
                .params(tripId, me, place.id(), in.pickup(), way.extraM(), way.extraMinutes()).update();
        tell(owner, trip, place, way.extraM(), way.extraMinutes(), null);
        return mine(tripId);
    }

    // ---- the owner

    @Transactional(readOnly = true)
    List<View> ofTrip(UUID tripId) {
        own(tripId);
        return views(tripId, jdbc.sql("SELECT * FROM cs_place_requests WHERE trip_id = ? ORDER BY status = 'SENT' DESC, created_at").param(tripId).query(Row.class).list(), true);
    }

    List<View> answer(UUID tripId, UUID id, boolean yes) {
        own(tripId);
        var trip = trips.lock(tripId).orElseThrow();
        var row = jdbc.sql("SELECT * FROM cs_place_requests WHERE id = ? AND trip_id = ?").params(id, tripId).query(Row.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PLACE_REQUEST_NOT_FOUND", "There is no such request."));
        if (row.status() != Status.SENT) {
            throw conflict("PLACE_ANSWERED", "This request has an answer already.");
        }
        var place = places.byId(List.of(row.locationId())).get(row.locationId());
        if (yes) {
            requireOnSale(trip);
            // The owner may have agreed to another place since this passenger asked.
            if (row.extraM() + detours(tripId) > trip.detourKm() * 1000) {
                throw conflict("PLACE_TOO_FAR", "With the other places, the way would be longer than you allow.");
            }
            add(trip, place, row.pickup(), !row.pickup());
        }
        jdbc.sql("UPDATE cs_place_requests SET status = ?, answered_at = now() WHERE id = ?").params(yes ? "ACCEPTED" : "REFUSED", id).update();
        tell(row.passengerId(), trip, place, row.extraM(), row.extraMinutes(), yes);
        return ofTrip(tripId);
    }

    /** The owner adds a stop to a trip on sale. The owner decides how far it is. */
    void add(UUID tripId, UUID placeId, boolean pickup, boolean dropoff) {
        own(tripId);
        var trip = trips.lock(tripId).orElseThrow();
        requireOnSale(trip);
        if (!pickup && !dropoff) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "STOPS_WRONG", "People get on or off at a stop.");
        }
        add(trip, places.usable(placeId, trip.ownerId()), pickup, dropoff);
    }

    // ----

    private void add(Trip trip, Place place, boolean pickup, boolean dropoff) {
        var stops = stops(trip);
        var there = stops.stream().filter(stop -> stop.place().id().equals(place.id())).findFirst();
        if (there.isPresent()) {
            boolean first = there.get().equals(stops.getFirst());
            boolean last = there.get().equals(stops.getLast());
            jdbc.sql("UPDATE cs_trip_stops SET allows_pickup = allows_pickup OR ?, allows_dropoff = allows_dropoff OR ? WHERE id = ?")
                    .params(pickup && !last, dropoff && !first, there.get().id()).update();
            return;
        }
        if (stops.size() >= MOST_STOPS) {
            throw conflict("TOO_MANY_STOPS", "This trip has 20 stops already.");
        }
        var way = way(trip, place, pickup);
        // In two steps, because each number is there once.
        jdbc.sql("UPDATE cs_trip_stops SET stop_no = stop_no + 1000 WHERE trip_id = ? AND stop_no > ?").params(trip.id(), way.after()).update();
        jdbc.sql("UPDATE cs_trip_stops SET stop_no = stop_no - 999 WHERE trip_id = ? AND stop_no > 1000").param(trip.id()).update();
        jdbc.sql("""
                INSERT INTO cs_trip_stops (trip_id, stop_no, label, location_id, geo, allows_pickup, allows_dropoff, planned_at)
                VALUES (?, ?, ?, ?, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ?, ?, ?)
                """).params(trip.id(), way.after() + 1, place.nameEn(), place.id(), place.longitude(), place.latitude(), pickup, dropoff, time(way.at())).update();
    }

    /** Between the two stops where it makes the way least longer. */
    private Way way(Trip trip, Place place, boolean pickup) {
        var stops = stops(trip);
        var there = stops.stream().filter(stop -> stop.place().id().equals(place.id())).findFirst();
        if (there.isPresent()) {
            var stop = there.get();
            if (pickup ? stop.pickup() || stop.equals(stops.getLast()) : stop.dropoff() || stop.equals(stops.getFirst())) {
                throw conflict("PLACE_THERE", "The car already stops there.");
            }
            return new Way(stops.indexOf(stop), 0, 0, stop.at());
        }
        Way best = null;
        for (int i = 0; i + 1 < stops.size(); i++) {
            var from = stops.get(i);
            var to = stops.get(i + 1);
            int direct = routes.estimatedMetres(from.place().id(), to.place().id());
            int first = routes.estimatedMetres(from.place().id(), place.id());
            int second = routes.estimatedMetres(place.id(), to.place().id());
            int extra = Math.max(0, first + second - direct);
            if (best == null || extra < best.extraM()) {
                var time = Duration.between(from.at(), to.at());
                long seconds = first + second == 0 ? 0 : time.toSeconds() * first / (first + second);
                int minutes = direct == 0 ? 0 : Math.toIntExact(Math.ceilDiv(time.toSeconds() * extra, 60L * direct));
                best = new Way(i + 1, extra, minutes, from.at().plusSeconds(seconds - seconds % 60));
            }
        }
        return best;
    }

    private List<StopView> stops(Trip trip) {
        return trips.stops(List.of(trip.id())).get(trip.id());
    }

    private int detours(UUID tripId) {
        return jdbc.sql("SELECT coalesce(sum(extra_m), 0) FROM cs_place_requests WHERE trip_id = ? AND status = 'ACCEPTED'").param(tripId).query(Integer.class).single();
    }

    private void tell(UUID receiver, Trip trip, Place place, int metres, int minutes, Boolean accepted) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new CarPlaceMoved(
                receiver, trip.id(), place.name(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(), kilometres(metres), minutes, accepted));
    }

    private List<View> views(UUID tripId, List<Row> rows, boolean owner) {
        if (rows.isEmpty()) {
            return List.of();
        }
        var found = places.byId(rows.stream().map(Row::locationId).collect(Collectors.toSet()));
        var names = people.names(rows.stream().map(Row::passengerId).collect(Collectors.toSet()));
        var stops = trips.stops(List.of(tripId)).get(tripId).stream().collect(Collectors.toMap(stop -> stop.place().id(), StopView::id, (a, b) -> a));
        return rows.stream().map(row -> new View(
                row.id(), found.get(row.locationId()).name(), row.pickup(), row.status(), kilometres(row.extraM()), row.extraMinutes(), row.createdAt(),
                owner ? names.get(row.passengerId()) : null, row.status() == Status.ACCEPTED ? stops.get(row.locationId()) : null)).toList();
    }

    private static int kilometres(int metres) {
        return Math.ceilDiv(metres, 1000);
    }

    private void own(UUID tripId) {
        var mine = owners.ofUser(CurrentUser.id()).map(owner -> owner.id());
        if (trips.find(tripId).filter(trip -> mine.filter(trip.ownerId()::equals).isPresent()).isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
        }
    }

    private static void requireOnSale(Trip trip) {
        if (trip.status() != CarTripDto.Status.PUBLISHED || !trip.departsAt().isAfter(Instant.now())) {
            throw conflict("TRIP_NOT_POSSIBLE", "Places can be added only while the trip is on sale.");
        }
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException notOnSale() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_ON_SALE", "This trip cannot be booked any more.");
    }
}
