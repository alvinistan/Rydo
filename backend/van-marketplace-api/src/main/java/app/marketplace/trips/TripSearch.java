package app.marketplace.trips;

import static app.marketplace.trips.TripRepository.time;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.CompanyRatings;
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.Offer;
import app.marketplace.trips.TripDto.OfferDetail;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.SeatState;
import app.marketplace.trips.TripDto.SeatView;
import app.marketplace.trips.TripDto.StopView;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.vehicles.TripVehicles;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What passengers see. Only trips that can be booked at this moment, and nothing private about companies or drivers. */
@Service
@Transactional(readOnly = true)
class TripSearch {

    private static final int MOST = 100;

    private record Match(UUID tripId, UUID pickupId, UUID dropoffId) {}

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final Places places;
    private final Owners owners;
    private final CompanyRatings ratings;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Seats seats;
    private final Pricing pricing;
    private final ZoneId zone;

    TripSearch(
            JdbcClient jdbc, TripRepository trips, Places places, Owners owners, CompanyRatings ratings, Drivers drivers, TripVehicles vehicles, Seats seats, Pricing pricing,
            MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.places = places;
        this.owners = owners;
        this.ratings = ratings;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.seats = seats;
        this.pricing = pricing;
        this.zone = properties.timeZone();
    }

    /** Trips on which this many people can get on near one place and off near another. The day is that of the pickup. */
    List<Offer> search(UUID from, UUID to, LocalDate day, int passengers, Product product) {
        if (from.equals(to)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SAME_PLACE", "Choose two different places.");
        }
        places.usable(from);
        places.usable(to);
        var matches = jdbc.sql("""
                SELECT t.id AS trip_id, p.id AS pickup_id, d.id AS dropoff_id FROM trips t
                CROSS JOIN LATERAL (SELECT * FROM trip_stops s WHERE s.trip_id = t.id AND s.allows_pickup AND s.location_id IN (:from) ORDER BY s.stop_no LIMIT 1) p
                CROSS JOIN LATERAL (SELECT * FROM trip_stops s WHERE s.trip_id = t.id AND s.allows_dropoff AND s.location_id IN (:to)
                                      AND s.stop_no > p.stop_no ORDER BY s.stop_no DESC LIMIT 1) d
                -- The stops of one day at one place are few, and they have an index.
                WHERE t.id IN (SELECT trip_id FROM trip_stops WHERE allows_pickup AND location_id IN (:from) AND planned_at >= :start AND planned_at < :end)
                  AND t.status = 'PUBLISHED' AND t.departs_at > now() AND t.departs_at < :end AND t.arrives_at > :start
                  AND p.planned_at >= :start AND p.planned_at < :end AND t.product_type IN (:products)
                ORDER BY p.planned_at, t.id LIMIT :most
                """).param("from", places.around(from)).param("to", places.around(to))
                .param("start", day.atStartOfDay(zone).toOffsetDateTime()).param("end", day.plusDays(1).atStartOfDay(zone).toOffsetDateTime())
                .param("products", product == null ? List.of("RETURN_TRIP", "SCHEDULED") : List.of(product.name())).param("most", MOST)
                .query(Match.class).list();
        return offers(matches).stream().filter(offer -> offer.seatPrice() != null && offer.freeSeats() >= passengers
                || offer.wholeVehiclePrice() != null && offer.seats() >= passengers).toList();
    }

    OfferDetail detail(UUID id) {
        var trip = trips.find(id).orElseThrow(TripSearch::notOnSale);
        var stops = trips.stops(List.of(id)).getOrDefault(id, List.of());
        if (trip.status() != TripDto.Status.PUBLISHED || trip.product() == Product.PRIVATE_HIRE || !trip.departsAt().isAfter(Instant.now())) {
            throw notOnSale();
        }
        var offer = offers(List.of(new Match(id, stops.getFirst().id(), stops.getLast().id()))).stream().findFirst().orElseThrow(TripSearch::notOnSale);
        return new OfferDetail(offer, stops, trip.description(), seatMap(trip));
    }

    private List<SeatView> seatMap(Trip trip) {
        var places = vehicles.seats(trip.layoutId()).stream().collect(Collectors.toMap(TripVehicles.Seat::label, seat -> seat));
        return seats.ofTrip(trip.id()).stream().map(seat -> {
            var place = places.get(seat.label());
            return new SeatView(seat.seatNo(), seat.label(), place.row(), place.column(), seat.ladies(), SeatState.valueOf(seat.state()));
        }).toList();
    }

    private List<Offer> offers(List<Match> matches) {
        if (matches.isEmpty()) {
            return List.of();
        }
        var ids = matches.stream().map(Match::tripId).toList();
        var found = jdbc.sql(TripRepository.SELECT + "WHERE t.id IN (:ids)").param("ids", ids).query(Trip.class).list().stream()
                .collect(Collectors.toMap(Trip::id, trip -> trip));
        var stops = trips.stops(ids);
        var counts = seats.counts(ids);
        var assignments = trips.assignments(ids);
        var people = drivers.byId(assignments.values().stream().map(TripRepository.Assignment::driverId).collect(Collectors.toSet()));
        var companies = owners.verifiedNames(found.values().stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var rated = ratings.of(companies.keySet());
        var vans = vehicles.byId(found.values().stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(found.values().stream().flatMap(t -> List.of(t.originId(), t.destinationId()).stream()).collect(Collectors.toSet()));
        // Many trips of one company share their terms.
        Map<List<Object>, Pricing.Cancellation> terms = new HashMap<>();
        return matches.stream().filter(match -> {
            var trip = found.get(match.tripId());
            var assignment = assignments.get(trip.id());
            // A company, van or driver may have been suspended after the trip went on sale.
            return companies.containsKey(trip.ownerId()) && vans.get(trip.vehicleId()).onSale() && assignment != null
                    && people.get(assignment.driverId()).mayDriveOn(LocalDate.ofInstant(trip.arrivesAt(), zone));
        }).map(match -> {
            var t = found.get(match.tripId());
            var van = vans.get(t.vehicleId());
            var count = counts.get(t.id());
            var term = terms.computeIfAbsent(List.of(t.ownerId(), t.product()), key -> pricing.cancellation(t.ownerId(), t.product().name()));
            var mode = t.lockedMode() == null ? t.mode() : t.lockedMode();
            return new Offer(
                    t.id(), t.product(), companies.get(t.ownerId()), van.title(), van.brand(), van.roofType(), van.categoryId(), van.airConditioned(), van.luggagePieces(),
                    van.luggageNote(), van.features(), names.get(t.originId()).name(), names.get(t.destinationId()).name(),
                    stop(stops.get(t.id()), match.pickupId()), stop(stops.get(t.id()), match.dropoffId()), count.total(), count.free(),
                    mode == Mode.PRIVATE_ONLY ? null : t.seatPrice(),
                    mode == Mode.SEAT_ONLY || !count.untouched() ? null : t.wholeVehiclePrice(), term.freeUntilHours(), term.lateRefundPercent(),
                    rated.get(t.ownerId()));
        }).toList();
    }

    /** Those of these trips that can be booked now, from the first stop to the last. */
    Map<UUID, Offer> onSale(List<UUID> ids) {
        var stops = trips.stops(ids);
        return offers(ids.stream().map(id -> new Match(id, stops.get(id).getFirst().id(), stops.get(id).getLast().id())).toList()).stream()
                .collect(Collectors.toMap(Offer::id, offer -> offer));
    }

    private static StopView stop(List<StopView> stops, UUID id) {
        return stops.stream().filter(stop -> stop.id().equals(id)).findFirst().orElseThrow();
    }

    private static ApiException notOnSale() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_ON_SALE", "This trip cannot be booked any more.");
    }
}
