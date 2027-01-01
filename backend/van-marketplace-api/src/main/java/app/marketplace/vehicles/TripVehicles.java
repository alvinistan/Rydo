package app.marketplace.vehicles;

import app.marketplace.vehiclecatalog.Catalogue;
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
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What trips need to know about vehicles. */
@Service
@Transactional(readOnly = true)
public class TripVehicles {

    /**
     * @param wholeOnly it has no seats but the front one, so that it cannot sell single seats
     * @param onSale approved and in use. The papers are a separate question, because they depend on the day.
     */
    public record TripVehicle(
            UUID id, UUID ownerId, String registrationNumber, String brand, String title, String roofType, UUID categoryId, boolean airConditioned, Integer luggagePieces,
            String luggageNote, UUID layoutId, boolean onSale, boolean wholeOnly, List<UUID> features, Integer year, String transmission) {}

    public record Seat(String label, int row, int column, boolean ladies, boolean closed) {}

    private final JdbcClient jdbc;
    private final Vehicles vehicles;
    private final Catalogue catalogue;

    TripVehicles(JdbcClient jdbc, Vehicles vehicles, Catalogue catalogue) {
        this.jdbc = jdbc;
        this.vehicles = vehicles;
        this.catalogue = catalogue;
    }

    public List<TripVehicle> ofOwner(UUID ownerId) {
        return load("v.owner_id = :value AND v.operating_status <> 'RETIRED'", ownerId);
    }

    public Map<UUID, TripVehicle> byId(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : load("v.id IN (:value)", ids).stream().collect(Collectors.toMap(TripVehicle::id, vehicle -> vehicle));
    }

    /** Who has an approved vehicle with this many seats. */
    public List<UUID> ownersWith(int seats, boolean airConditioned) {
        return jdbc.sql("""
                SELECT DISTINCT v.owner_id FROM vehicles v JOIN vehicle_seat_layouts l ON l.vehicle_id = v.id AND l.is_current
                WHERE v.verification_status = 'VERIFIED' AND v.operating_status = 'ACTIVE' AND (v.air_conditioned OR NOT ?)
                  AND (SELECT count(*) FROM vehicle_seats s WHERE s.layout_id = l.id AND NOT s.closed) >= ?
                """).params(airConditioned, seats).query(UUID.class).list();
    }

    /** Registration, insurance and revenue licence are approved and still valid on this day. */
    public boolean papersValidOn(UUID vehicleId, LocalDate day) {
        return vehicles.documents().valid(vehicleId, day).containsAll(Vehicles.NEEDED);
    }

    public List<Seat> seats(UUID layoutId) {
        return jdbc.sql("""
                SELECT label, row_no AS row, column_no AS "column", ladies_designated AS ladies, closed FROM vehicle_seats
                WHERE layout_id = ? ORDER BY row_no, column_no
                """).param(layoutId).query(Seat.class).list();
    }

    /** What the owner entered about the features: true, a number or a text, by feature. */
    public Map<UUID, String> featureValues(UUID vehicleId) {
        return jdbc.sql("SELECT feature_id, value FROM vehicle_feature_values WHERE vehicle_id = ? AND value <> 'false'").param(vehicleId)
                .query((row, n) -> Map.entry(row.getObject(1, UUID.class), row.getString(2))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    /** Who usually drives the vehicle at this moment: PRIMARY or BACKUP by driver. */
    public Map<UUID, String> usualDrivers(UUID vehicleId, Instant at) {
        return jdbc.sql("SELECT driver_id, assignment_role FROM vehicle_driver_assignments WHERE vehicle_id = ? AND effective @> ?")
                .params(vehicleId, OffsetDateTime.ofInstant(at, ZoneOffset.UTC))
                .query((row, n) -> Map.entry(row.getObject(1, UUID.class), row.getString(2))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    /** The key of one photo, for {@code Pictures}. */
    public Optional<String> photo(UUID vehicleId, VehicleDto.PhotoView view) {
        return jdbc.sql("SELECT storage_key FROM vehicle_images WHERE vehicle_id = ? AND view_type = ?").params(vehicleId, view.name()).query(String.class).optional();
    }

    private List<TripVehicle> load(String where, Object value) {
        record Row(
                UUID id, UUID ownerId, UUID variantId, String registrationNumber, String roofType, UUID categoryId, boolean airConditioned, Integer luggagePieces,
                String luggageCapacityNote, UUID layoutId, boolean onSale, boolean wholeOnly, Integer year, String transmission) {}
        var rows = jdbc.sql("""
                SELECT v.id, v.owner_id, v.variant_id, v.registration_number, v.roof_type, v.category_id, v.air_conditioned, v.luggage_pieces::int AS luggage_pieces,
                       v.luggage_capacity_note, l.id AS layout_id,
                       v.verification_status = 'VERIFIED' AND v.operating_status = 'ACTIVE' AS on_sale,
                       coalesce(v.verified_passenger_seats, v.declared_passenger_seats) > 1
                         AND (SELECT count(*) = 1 AND bool_and(row_no = 1) FROM vehicle_seats s WHERE s.layout_id = l.id) AS whole_only,
                       v.manufacture_year::int AS year, v.transmission
                FROM vehicles v JOIN vehicle_seat_layouts l ON l.vehicle_id = v.id AND l.is_current WHERE\s""" + where + " ORDER BY v.created_at")
                .param("value", value).query(Row.class).list();
        if (rows.isEmpty()) {
            return List.of();
        }
        var models = catalogue.models(rows.stream().map(Row::variantId).collect(Collectors.toSet()));
        var features = jdbc.sql("SELECT vehicle_id, feature_id FROM vehicle_feature_values WHERE vehicle_id IN (:ids) AND value <> 'false'")
                .param("ids", rows.stream().map(Row::id).toList())
                .query((row, n) -> Map.entry(row.getObject(1, UUID.class), row.getObject(2, UUID.class))).list().stream()
                .collect(Collectors.groupingBy(Map.Entry::getKey, Collectors.mapping(Map.Entry::getValue, Collectors.toList())));
        return rows.stream().map(r -> new TripVehicle(
                r.id, r.ownerId, r.registrationNumber, models.get(r.variantId).brand(), models.get(r.variantId).title(), r.roofType, r.categoryId, r.airConditioned, r.luggagePieces,
                r.luggageCapacityNote, r.layoutId, r.onSale, r.wholeOnly, features.getOrDefault(r.id, List.of()), r.year, r.transmission)).toList();
    }
}
