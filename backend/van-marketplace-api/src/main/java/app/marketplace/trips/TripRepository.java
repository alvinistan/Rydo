package app.marketplace.trips;

import app.marketplace.locations.Places;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.StopKind;
import app.marketplace.trips.TripDto.StopView;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads the tables of trips. */
@Repository
class TripRepository {

    record Trip(
            UUID id, String reference, UUID ownerId, UUID vehicleId, UUID originId, UUID destinationId, Product product, Instant departsAt,
            Instant arrivesAt, Mode mode, Mode lockedMode, int passengerSeats, UUID layoutId, BigDecimal seatPrice, BigDecimal wholeVehiclePrice,
            String description, Status status, boolean acceptsTransfers, LocalDate serviceDate, Instant startedAt,
            Instant completedAt, String closed, boolean ownSeats) {

        /** Labels of the seats that are not for sale. */
        List<String> closedSeats() {
            return closed.isEmpty() ? List.of() : List.of(closed.split(","));
        }

        /** How many passenger seats are for sale or sold. */
        int openSeats() {
            return passengerSeats - closedSeats().size();
        }

        /** Until the trip leaves, unless a group has or wants the whole van. */
        boolean canChangeSeats() {
            return status == Status.DRAFT || status == Status.PUBLISHED && product != Product.PRIVATE_HIRE && lockedMode != Mode.PRIVATE_ONLY
                    && departsAt.isAfter(Instant.now());
        }
    }

    record Assignment(UUID id, UUID tripId, UUID driverId, String status) {}

    static final String SELECT = """
            SELECT t.id, t.reference, t.owner_id, t.vehicle_id, t.origin_id, t.destination_id, t.product_type AS product, t.departs_at, t.arrives_at,
                   t.declared_mode AS mode, t.locked_mode, t.passenger_seats, t.layout_id, t.seat_price, t.whole_vehicle_price, t.description,
                   t.status, t.accepts_transfers, t.service_date, t.actual_started_at AS started_at, t.actual_completed_at AS completed_at,
                   array_to_string(t.closed_seats, ',') AS closed, t.own_seats
            FROM trips t\s""";

    private final JdbcClient jdbc;
    private final Places places;

    TripRepository(JdbcClient jdbc, Places places) {
        this.jdbc = jdbc;
        this.places = places;
    }

    Optional<Trip> find(UUID id) {
        return jdbc.sql(SELECT + "WHERE t.id = ?").param(id).query(Trip.class).optional();
    }

    /** Everything that changes a trip starts here, so that two changes wait for each other. */
    Optional<Trip> findForChange(UUID id) {
        return jdbc.sql(SELECT + "WHERE t.id = ? FOR UPDATE").param(id).query(Trip.class).optional();
    }

    Map<UUID, List<StopView>> stops(Collection<UUID> tripIds) {
        record Row(UUID id, UUID tripId, UUID locationId, boolean pickup, Instant at) {}
        if (tripIds.isEmpty()) {
            return Map.of();
        }
        var rows = jdbc.sql("""
                SELECT id, trip_id, location_id, allows_pickup AS pickup, planned_at AS at FROM trip_stops
                WHERE trip_id IN (:ids) ORDER BY trip_id, stop_no
                """).param("ids", tripIds).query(Row.class).list();
        var names = places.byId(rows.stream().map(Row::locationId).collect(Collectors.toSet()));
        return rows.stream().collect(Collectors.groupingBy(Row::tripId, Collectors.mapping(
                r -> {
                    var place = names.get(r.locationId);
                    return new StopView(r.id, place.name(), place.latitude(), place.longitude(), r.pickup ? StopKind.PICKUP : StopKind.DROPOFF, r.at);
                }, Collectors.toList())));
    }

    /** The drivers that trips have now or had when they ended. */
    Map<UUID, Assignment> assignments(Collection<UUID> tripIds) {
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT id, trip_id, driver_id, status FROM trip_assignments
                WHERE trip_id IN (:ids) AND status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP','COMPLETED','PAUSED')
                """).param("ids", tripIds).query(Assignment.class).list().stream().collect(Collectors.toMap(Assignment::tripId, a -> a));
    }

    static OffsetDateTime time(Instant at) {
        return OffsetDateTime.ofInstant(at, ZoneOffset.UTC);
    }
}
