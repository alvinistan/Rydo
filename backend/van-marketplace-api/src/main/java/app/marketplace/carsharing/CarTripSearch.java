package app.marketplace.carsharing;

import static app.marketplace.carsharing.CarTripRepository.time;

import app.marketplace.carsharing.CarOwnerDto.CheckStatus;
import app.marketplace.carsharing.CarTripDto.Day;
import app.marketplace.carsharing.CarTripDto.FeatureView;
import app.marketplace.carsharing.CarTripDto.Offer;
import app.marketplace.carsharing.CarTripDto.OfferDetail;
import app.marketplace.carsharing.CarTripDto.SeatView;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.StopView;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.vehicles.TripVehicles;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Comparator;
import java.util.List;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What passengers see: only trips on sale at this moment, never the number plate, the full name or the phone of the owner. */
@Service
@Transactional(readOnly = true)
class CarTripSearch {

    private static final int MOST = 100;
    private static final int DAYS = 30;

    private record Match(UUID tripId, UUID pickupId, UUID dropoffId) {}

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final Approvals approvals;
    private final CarOfferTerms terms;
    private final Places places;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final CarReviews reviews;
    private final ZoneId zone;

    CarTripSearch(
            JdbcClient jdbc, CarTripRepository trips, Approvals approvals, CarOfferTerms terms, Places places, Owners owners, Drivers drivers,
            TripVehicles vehicles, CarReviews reviews, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.approvals = approvals;
        this.terms = terms;
        this.places = places;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.reviews = reviews;
        this.zone = properties.timeZone();
    }

    /**
     * Trips on which this many people can get on near one place and off near another. The day is that of the pickup.
     *
     * @param via a place between the two where the car must stop, or null
     */
    List<Offer> search(UUID from, UUID to, UUID via, LocalDate day, int passengers) {
        return find(from, to, via, day, day, passengers, MOST);
    }

    /** The days from this one on that have cars. Days without a car are left out. */
    List<Day> days(UUID from, UUID to, UUID via, LocalDate first, int passengers) {
        var byDay = find(from, to, via, first, first.plusDays(DAYS - 1), passengers, MOST * 5).stream()
                .collect(Collectors.groupingBy(offer -> LocalDate.ofInstant(offer.pickup().at(), zone), TreeMap::new, Collectors.toList()));
        return byDay.entrySet().stream().map(day -> new Day(
                day.getKey(), day.getValue().size(), day.getValue().stream().map(Offer::seatPrice).min(Comparator.naturalOrder()).orElseThrow())).toList();
    }

    private List<Offer> find(UUID from, UUID to, UUID via, LocalDate first, LocalDate last, int passengers, int most) {
        requireOpen();
        if (from.equals(to)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SAME_PLACE", "Choose two different places.");
        }
        places.usable(from);
        places.usable(to);
        if (via != null) {
            places.usable(via);
        }
        var matches = jdbc.sql("""
                SELECT t.id AS trip_id, p.id AS pickup_id, d.id AS dropoff_id FROM cs_trips t
                CROSS JOIN LATERAL (SELECT * FROM cs_trip_stops s WHERE s.trip_id = t.id AND s.allows_pickup AND s.location_id IN (:from) ORDER BY s.stop_no LIMIT 1) p
                CROSS JOIN LATERAL (SELECT * FROM cs_trip_stops s WHERE s.trip_id = t.id AND s.allows_dropoff AND s.location_id IN (:to)
                                      AND s.stop_no > p.stop_no ORDER BY s.stop_no DESC LIMIT 1) d
                WHERE t.status = 'PUBLISHED' AND t.departs_at > now() AND t.departs_at < :end AND t.arrives_at > :start
                  AND t.id IN (SELECT s.trip_id FROM cs_trip_stops s WHERE s.allows_pickup AND s.location_id IN (:from) AND s.planned_at >= :start AND s.planned_at < :end)
                  AND p.planned_at >= :start AND p.planned_at < :end AND cs_open(t.departs_at)
                  AND (:anyWay OR EXISTS (SELECT 1 FROM cs_trip_stops s WHERE s.trip_id = t.id AND s.stop_no > p.stop_no AND s.stop_no < d.stop_no AND s.location_id IN (:via)))
                  AND NOT EXISTS (SELECT 1 FROM cs_withdrawn_trips w WHERE w.trip_id = t.id)
                  AND NOT EXISTS (SELECT 1 FROM owners o WHERE o.id = t.owner_id AND cs_blocked(o.user_id, :me::uuid))
                ORDER BY p.planned_at, t.id LIMIT :most
                """).param("from", places.around(from)).param("to", places.around(to))
                .param("anyWay", via == null).param("via", via == null ? List.of(from) : places.around(via))
                .param("start", first.atStartOfDay(zone).toOffsetDateTime()).param("end", last.plusDays(1).atStartOfDay(zone).toOffsetDateTime()).param("most", most)
                .param("me", CurrentUser.ifLoggedIn().orElse(null), java.sql.Types.OTHER)
                .query(Match.class).list();
        return offers(matches).stream().filter(offer -> offer.freeSeats() >= passengers).toList();
    }

    OfferDetail detail(UUID id) {
        requireOpen();
        var trip = trips.find(id).filter(t -> t.status() == Status.PUBLISHED && t.withdrawnReason() == null && t.departsAt().isAfter(Instant.now())
                && jdbc.sql("SELECT cs_open(?)").param(time(t.departsAt())).query(Boolean.class).single()).orElseThrow(CarTripSearch::notOnSale);
        // Somebody who is blocked is not told so.
        if (CurrentUser.ifLoggedIn().filter(me -> isBlocked(trip.ownerId(), me)).isPresent()) {
            throw notOnSale();
        }
        var stops = trips.stops(List.of(id)).get(id);
        var offer = offers(List.of(new Match(id, stops.getFirst().id(), stops.getLast().id()))).stream().findFirst().orElseThrow(CarTripSearch::notOnSale);
        var since = jdbc.sql("SELECT created_at FROM cs_check_history WHERE owner_id = ? AND vehicle_id IS NULL AND to_status = 'VERIFIED' ORDER BY id LIMIT 1")
                .param(trip.ownerId()).query(Instant.class).optional().orElseGet(Instant::now);
        return new OfferDetail(
                offer, stops, trips.seats(id).stream().map(seat -> new SeatView(seat.seatNo(), seat.label(), seat.free(), !seat.blocked())).toList(),
                vehicles.featureValues(trip.vehicleId()).entrySet().stream().map(value -> new FeatureView(value.getKey(), value.getValue())).toList(),
                LocalDate.ofInstant(since, zone), terms.of(trip.ownerId()).on(trip).lowestOffer(), trip.detourKm());
    }

    /** Only while the trip can be booked, so that nobody can collect the people of this service. */
    CarReviewDto.Profile profile(UUID id) {
        var detail = detail(id);
        return reviews.profile(trips.find(id).orElseThrow().ownerId(), detail.offer().owner(), detail.ownerSince());
    }

    private boolean isBlocked(UUID ownerId, UUID person) {
        return jdbc.sql("SELECT cs_blocked(user_id, ?) FROM owners WHERE id = ?").params(person, ownerId).query(Boolean.class).single();
    }

    private List<Offer> offers(List<Match> matches) {
        if (matches.isEmpty()) {
            return List.of();
        }
        var ids = matches.stream().map(Match::tripId).toList();
        var found = jdbc.sql(CarTripRepository.SELECT + "WHERE t.id IN (:ids)").param("ids", ids).query(Trip.class).list().stream()
                .collect(Collectors.toMap(Trip::id, trip -> trip));
        var stops = trips.stops(ids);
        var people = drivers.byId(found.values().stream().map(Trip::driverId).collect(Collectors.toSet()));
        var verified = owners.verifiedNames(found.values().stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var cars = vehicles.byId(found.values().stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(found.values().stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        var profiles = CheckRecords.owners(jdbc);
        var approvedCars = CheckRecords.cars(jdbc);
        var settings = found.values().stream().map(Trip::ownerId).distinct().collect(Collectors.toMap(id -> id, terms::of));
        var ratings = reviews.ofOwners(settings.keySet());
        return matches.stream().filter(match -> {
            var trip = found.get(match.tripId());
            // The owner or the car may have been suspended after the trip went on sale.
            return verified.containsKey(trip.ownerId()) && cars.get(trip.vehicleId()).onSale() && approved(profiles, trip.ownerId())
                    && approved(approvedCars, trip.vehicleId()) && people.get(trip.driverId()).mayDriveOn(LocalDate.ofInstant(trip.arrivesAt(), zone));
        }).map(match -> {
            var t = found.get(match.tripId());
            var car = cars.get(t.vehicleId());
            return new Offer(
                    t.id(), shortName(people.get(t.driverId()).fullName()), car.title(), car.year(), car.airConditioned(), car.transmission(), car.luggagePieces(),
                    names.get(t.originId()).name(), names.get(t.destinationId()).name(), stop(stops.get(t.id()), match.pickupId()),
                    stop(stops.get(t.id()), match.dropoffId()), t.openSeats(), t.freeSeats(), t.seatPrice(),
                    settings.get(t.ownerId()).on(t).lowestOffer() != null, t.bags(), t.bagKg(), t.wishes(), ratings.get(t.ownerId()));
        }).toList();
    }

    private static boolean approved(CheckRecords checks, UUID id) {
        return checks.find(id).filter(entry -> entry.status() == CheckStatus.VERIFIED).isPresent();
    }

    /** "Kumar Aravinthan" becomes "K. Aravinthan". Letters of Tamil and Sinhala keep their vowel signs. */
    static String shortName(String fullName) {
        var words = fullName.strip().split("\\s+");
        var name = new StringBuilder();
        for (int i = 0; i < words.length - 1; i++) {
            name.append(firstLetter(words[i])).append(". ");
        }
        return name.append(words[words.length - 1]).toString();
    }

    static String firstLetter(String word) {
        var letter = java.util.regex.Pattern.compile("^\\X").matcher(word);
        return letter.find() ? letter.group() : "";
    }

    private void requireOpen() {
        if (!approvals.isOpen()) {
            throw new ApiException(HttpStatus.CONFLICT, "CAR_SHARING_CLOSED", "Car Sharing is not open yet.");
        }
    }

    private static StopView stop(List<StopView> stops, UUID id) {
        return stops.stream().filter(stop -> stop.id().equals(id)).findFirst().orElseThrow();
    }

    private static ApiException notOnSale() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_ON_SALE", "This trip cannot be booked any more.");
    }
}
