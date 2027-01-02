package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripDto.SeatView;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.StopView;
import app.marketplace.carsharing.CarTripDto.Wish;
import app.marketplace.common.error.ApiException;
import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Arrays;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads shared trips. */
@Repository
class CarTripRepository {

    /**
     * @param sharedSeats all seats that the car may share
     * @param openSeats   those that the owner offers
     * @param bookedSeats paid for
     * @param heldSeats   kept for somebody who is paying at this moment
     * @param withdrawnReason why the team stopped the sale, or null
     */
    record Trip(
            UUID id, String reference, UUID ownerId, UUID vehicleId, UUID driverId, UUID originId, UUID destinationId, UUID planId, LocalDate serviceDate,
            UUID returnOfId, Instant departsAt, Instant arrivesAt, int sharedSeats, int openSeats, int bookedSeats, int heldSeats, BigDecimal seatPrice, boolean priceFixed, int detourKm,
            Integer bags, Integer bagKg, String wishList, Status status, Instant startedAt, Instant completedAt, String withdrawnReason) {

        int freeSeats() {
            return openSeats - bookedSeats - heldSeats;
        }

        List<Wish> wishes() {
            return wishList.isEmpty() ? List.of() : Arrays.stream(wishList.split(",")).map(Wish::valueOf).sorted().toList();
        }
    }

    static final String SELECT = """
            SELECT t.id, t.reference, t.owner_id, t.vehicle_id, t.driver_id, t.origin_id, t.destination_id, t.plan_id, t.service_date, t.return_of_id,
                   t.departs_at, t.arrives_at, t.shared_seats, t.seat_price, t.first_published_at IS NOT NULL AS price_fixed, t.max_detour_km::int AS detour_km, t.status, t.started_at, t.completed_at,
                   t.luggage_per_passenger::int AS bags, t.luggage_kg::int AS bag_kg,
                   (SELECT count(*) FROM cs_trip_seats s WHERE s.trip_id = t.id AND NOT s.blocked) AS open_seats,
                   (SELECT count(*) FROM cs_trip_seats s JOIN cs_bookings b ON b.id = s.booking_id
                     WHERE s.trip_id = t.id AND b.status <> 'PENDING_PAYMENT' AND cs_keeps_seats(b)) AS booked_seats,
                   (SELECT count(*) FROM cs_trip_seats s JOIN cs_bookings b ON b.id = s.booking_id
                     WHERE s.trip_id = t.id AND b.status = 'PENDING_PAYMENT' AND cs_keeps_seats(b)) AS held_seats,
                   coalesce((SELECT string_agg(wish, ',') FROM jsonb_object_keys(t.preferences) wish), '') AS wish_list,
                   (SELECT w.reason FROM cs_withdrawn_trips w WHERE w.trip_id = t.id) AS withdrawn_reason
            FROM cs_trips t\s""";

    private final JdbcClient jdbc;
    private final Places places;

    CarTripRepository(JdbcClient jdbc, Places places) {
        this.jdbc = jdbc;
        this.places = places;
    }

    static OffsetDateTime time(Instant at) {
        return OffsetDateTime.ofInstant(at, ZoneOffset.UTC);
    }

    Optional<Trip> find(UUID id) {
        return jdbc.sql(SELECT + "WHERE t.id = ?").param(id).query(Trip.class).optional();
    }

    Map<UUID, Trip> byId(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql(SELECT + "WHERE t.id IN (:ids)").param("ids", ids).query(Trip.class).list().stream()
                .collect(Collectors.toMap(Trip::id, trip -> trip));
    }

    /** Two people who change the same trip take turns. */
    Optional<Trip> lock(UUID id) {
        return jdbc.sql(SELECT + "WHERE t.id = ? FOR UPDATE OF t").param(id).query(Trip.class).optional();
    }

    Optional<Trip> lock(UUID planId, LocalDate day) {
        return jdbc.sql(SELECT + "WHERE t.plan_id = ? AND t.service_date = ? FOR UPDATE OF t").params(planId, day).query(Trip.class).optional();
    }

    /** Not when the team has stopped the trip, not the owner or the driver, and nobody who blocked them or was blocked by them. */
    boolean mayTravel(UUID tripId, UUID person) {
        return jdbc.sql("SELECT cs_may_travel(t, ?) FROM cs_trips t WHERE t.id = ?").params(person, tripId).query(Boolean.class).single();
    }

    /** Unlike a block between two people this one is no secret: the team has told the passenger. */
    void requireNotBarred(UUID person) {
        if (jdbc.sql("SELECT EXISTS (SELECT 1 FROM cs_barred_passengers WHERE user_id = ?)").param(person).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "CAR_SHARING_BARRED", "You cannot book shared cars at the moment.");
        }
    }

    Map<UUID, List<StopView>> stops(Collection<UUID> tripIds) {
        record Row(UUID id, UUID tripId, UUID locationId, boolean allowsPickup, boolean allowsDropoff, Instant plannedAt) {}
        if (tripIds.isEmpty()) {
            return Map.of();
        }
        var rows = jdbc.sql("""
                SELECT id, trip_id, location_id, allows_pickup, allows_dropoff, planned_at FROM cs_trip_stops WHERE trip_id IN (:ids) ORDER BY trip_id, stop_no
                """).param("ids", tripIds).query(Row.class).list();
        var names = places.byId(rows.stream().map(Row::locationId).collect(Collectors.toSet()));
        return rows.stream().collect(Collectors.groupingBy(Row::tripId, Collectors.mapping(
                s -> new StopView(s.id, names.get(s.locationId).name(), s.allowsPickup, s.allowsDropoff, s.plannedAt), Collectors.toList())));
    }

    /** Also by bookings that have ended, because they still point to the trip. */
    boolean isAskedFor(UUID tripId) {
        return jdbc.sql("SELECT cs_trip_has_requests(?)").param(tripId).query(Boolean.class).single();
    }

    List<SeatView> seats(UUID tripId) {
        return jdbc.sql("""
                SELECT s.seat_no, s.label, s.ladies AND NOT coalesce(cs_keeps_seats(b), false) AS ladies,
                  CASE WHEN s.blocked THEN 'NOT_AVAILABLE' WHEN NOT coalesce(cs_keeps_seats(b), false) THEN 'AVAILABLE'
                    WHEN b.status = 'PENDING_PAYMENT' THEN 'PENDING' ELSE 'BOOKED' END AS state
                FROM cs_trip_seats s LEFT JOIN cs_bookings b ON b.id = s.booking_id WHERE s.trip_id = ? ORDER BY s.seat_no
                """).param(tripId).query(SeatView.class).list();
    }
}
