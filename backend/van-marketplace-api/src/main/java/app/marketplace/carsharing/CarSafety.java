package app.marketplace.carsharing;

import app.marketplace.carsharing.CarBookingDto.BlockedPerson;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.releases.PassengerReleases;
import app.marketplace.tracking.TrackingDto.State;
import app.marketplace.users.Account;
import app.marketplace.users.Accounts;
import app.marketplace.vehicles.TripVehicles;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Who travels with whom, for reports and emergencies, and people who do not want to travel together. */
@Service
@Transactional
public class CarSafety {

    /** @param other the person on the other side: the owner for a passenger, and the passenger for the owner */
    public record Party(UUID bookingId, UUID tripId, boolean owner, UUID other) {}

    public record Ride(
            UUID id, String status, Places.Name from, Places.Name to, Instant departsAt, String owner, String ownerPhone, String car, String registrationNumber, String driver) {

        public String route(String language) {
            return CarBookingConfirmed.route(from, to, language);
        }
    }

    public record Place(double latitude, double longitude, Instant at) {}

    private static final String PAID_ONCE = "b.confirmed_at IS NOT NULL";

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTracking tracking;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Accounts accounts;
    private final CarPeople people;
    private final PassengerReleases releases;

    CarSafety(
            JdbcClient jdbc, CarTripRepository trips, CarTracking tracking, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Accounts accounts, CarPeople people, PassengerReleases releases) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.tracking = tracking;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.accounts = accounts;
        this.people = people;
        this.releases = releases;
    }

    // ---- for help and emergencies

    /** The registration of somebody who shares a car. */
    @Transactional(readOnly = true)
    public Optional<UUID> carOwner(UUID userId) {
        return jdbc.sql("SELECT p.owner_id FROM cs_owner_profiles p JOIN owners o ON o.id = p.owner_id WHERE o.user_id = ?").param(userId).query(UUID.class).optional();
    }

    /** Only the two people of a booking that was paid, also after it was cancelled. */
    @Transactional(readOnly = true)
    public Party party(UUID bookingId) {
        record Row(UUID tripId, UUID passengerId, UUID ownerUserId) {}
        var me = CurrentUser.id();
        return jdbc.sql("SELECT b.trip_id, b.passenger_id, o.user_id AS owner_user_id FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id "
                        + "WHERE b.id = ? AND " + PAID_ONCE).param(bookingId).query(Row.class).optional()
                .filter(row -> me.equals(row.passengerId()) || me.equals(row.ownerUserId()))
                .map(row -> new Party(bookingId, row.tripId(), me.equals(row.ownerUserId()), me.equals(row.ownerUserId()) ? row.passengerId() : row.ownerUserId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
    }

    @Transactional(readOnly = true)
    public boolean isOwnTrip(UUID tripId) {
        return trips.find(tripId).flatMap(trip -> owners.find(trip.ownerId())).filter(owner -> CurrentUser.id().equals(owner.userId())).isPresent();
    }

    @Transactional(readOnly = true)
    public Ride ride(UUID tripId) {
        var trip = trips.find(tripId).orElseThrow();
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        var car = vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId());
        var owner = owner(trip);
        return new Ride(
                tripId, trip.status().name(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(), trip.departsAt(), owners.find(trip.ownerId()).orElseThrow().displayName(), owner.phone(),
                car.title(), car.registrationNumber(), drivers.find(trip.driverId()).orElseThrow().fullName());
    }

    /** Also of car owners, who often have a name only in their registration. People without any name are not in the answer. */
    @Transactional(readOnly = true)
    public Map<UUID, String> names(Collection<UUID> ids) {
        return people.names(ids);
    }

    private Account owner(Trip trip) {
        return accounts.find(owners.find(trip.ownerId()).orElseThrow().userId()).orElseThrow();
    }

    @Transactional(readOnly = true)
    public String referenceOf(UUID bookingId) {
        return jdbc.sql("SELECT reference FROM cs_bookings WHERE id = ?").param(bookingId).query(String.class).single();
    }

    /** The last place of the car, also when it stopped sending. */
    @Transactional(readOnly = true)
    public Optional<Place> lastPlace(UUID tripId) {
        return jdbc.sql("""
                SELECT ST_Y(geo::geometry) AS latitude, ST_X(geo::geometry) AS longitude, recorded_at AS at
                FROM cs_locations WHERE trip_id = ? ORDER BY recorded_at DESC LIMIT 1
                """).param(tripId).query(Place.class).optional();
    }

    /** Whom the person wants to be told. */
    @Transactional(readOnly = true)
    public Optional<String> emergencyPhone() {
        return CarOwners.emergencyPhone(jdbc, CurrentUser.id());
    }

    /** The link with which family follows the car, or nothing if the trip has ended or the seats were given back. */
    public Optional<String> followLink(UUID bookingId) {
        var paid = jdbc.sql("SELECT status IN ('CONFIRMED','COMPLETED','NO_SHOW') FROM cs_bookings WHERE id = ?").param(bookingId).query(Boolean.class).single();
        return paid && tracking.stateOf(bookingId) != State.ENDED ? Optional.of(tracking.startSharing(bookingId).link()) : Optional.empty();
    }

    // ---- blocking

    /** The two no longer see trips of each other. Seats that are paid stay paid. */
    public void block(UUID bookingId) {
        jdbc.sql("INSERT INTO cs_blocks (blocker_id, blocked_id) VALUES (?, ?) ON CONFLICT DO NOTHING").params(CurrentUser.id(), party(bookingId).other()).update();
    }

    @Transactional(readOnly = true)
    List<BlockedPerson> blocked() {
        var ids = jdbc.sql("SELECT blocked_id FROM cs_blocks WHERE blocker_id = ? ORDER BY created_at DESC").param(CurrentUser.id()).query(UUID.class).list();
        var names = people.names(ids);
        // A passenger is named only to an owner who was allowed to see them on a trip.
        record Met(UUID person, UUID tripId) {}
        var met = ids.isEmpty() ? List.<Met>of() : jdbc.sql("""
                SELECT b.passenger_id AS person, b.trip_id FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
                WHERE o.user_id = :me AND b.passenger_id IN (:ids) AND b.confirmed_at IS NOT NULL
                """).param("me", CurrentUser.id()).param("ids", ids).query(Met.class).list();
        var shown = releases.shown(PassengerReleases.Service.CAR_SHARING, met.stream().map(Met::tripId).collect(java.util.stream.Collectors.toSet()));
        var known = jdbc.sql("SELECT DISTINCT o.user_id FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id WHERE b.passenger_id = ? AND b.confirmed_at IS NOT NULL")
                .param(CurrentUser.id()).query(UUID.class).set();
        met.stream().filter(one -> shown.contains(one.tripId())).forEach(one -> known.add(one.person()));
        return ids.stream().map(id -> new BlockedPerson(id, known.contains(id) ? CarTripSearch.shortName(names.getOrDefault(id, "")) : "")).toList();
    }

    void unblock(UUID person) {
        jdbc.sql("DELETE FROM cs_blocks WHERE blocker_id = ? AND blocked_id = ?").params(CurrentUser.id(), person).update();
    }
}
