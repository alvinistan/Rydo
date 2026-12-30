package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.StopView;
import app.marketplace.carsharing.CarTripDto.Wish;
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
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads shared trips. */
@Repository
class CarTripRepository {

    /**
     * @param sharedSeats all seats that the car may share
     * @param openSeats   those that the owner offers
     */
    record Trip(
            UUID id, String reference, UUID ownerId, UUID vehicleId, UUID driverId, UUID originId, UUID destinationId, UUID planId, LocalDate serviceDate,
            UUID returnOfId, Instant departsAt, Instant arrivesAt, int sharedSeats, int openSeats, BigDecimal seatPrice, boolean negotiable, int detourKm,
            Integer bags, Integer bagKg, String wishList, Status status) {

        List<Wish> wishes() {
            return wishList.isEmpty() ? List.of() : Arrays.stream(wishList.split(",")).map(Wish::valueOf).sorted().toList();
        }
    }

    record Seat(int seatNo, String label, boolean free) {}

    static final String SELECT = """
            SELECT t.id, t.reference, t.owner_id, t.vehicle_id, t.driver_id, t.origin_id, t.destination_id, t.plan_id, t.service_date, t.return_of_id,
                   t.departs_at, t.arrives_at, t.shared_seats, t.seat_price, t.negotiable, t.max_detour_km::int AS detour_km, t.status,
                   t.luggage_per_passenger::int AS bags, t.luggage_kg::int AS bag_kg,
                   (SELECT count(*) FROM cs_trip_seats s WHERE s.trip_id = t.id AND NOT s.blocked) AS open_seats,
                   coalesce((SELECT string_agg(wish, ',') FROM jsonb_object_keys(t.preferences) wish), '') AS wish_list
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

    /** Two people who change the same trip take turns. */
    Optional<Trip> lock(UUID id) {
        return jdbc.sql(SELECT + "WHERE t.id = ? FOR UPDATE OF t").param(id).query(Trip.class).optional();
    }

    Optional<Trip> lock(UUID planId, LocalDate day) {
        return jdbc.sql(SELECT + "WHERE t.plan_id = ? AND t.service_date = ? FOR UPDATE OF t").params(planId, day).query(Trip.class).optional();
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

    List<Seat> seats(UUID tripId) {
        return jdbc.sql("SELECT seat_no, label, NOT blocked AS free FROM cs_trip_seats WHERE trip_id = ? ORDER BY seat_no").param(tripId).query(Seat.class).list();
    }
}
