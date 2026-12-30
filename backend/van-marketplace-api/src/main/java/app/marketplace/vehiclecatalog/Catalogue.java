package app.marketplace.vehiclecatalog;

import app.marketplace.common.error.ApiException;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What other modules may ask the catalogue. It never tells how many seats a real vehicle has. */
@Service
@Transactional(readOnly = true)
public class Catalogue {

    public record Model(UUID variantId, String brand, String model, String code, String variant, String bodyType, String roofType, boolean active) {

        /** For example "Toyota Hiace KDH". */
        public String title() {
            return brand + " " + model;
        }
    }

    private static final String SELECT = """
            SELECT v.id AS variant_id, b.name AS brand, m.name AS model, v.model_code AS code, v.name AS variant, v.body_type, v.roof_type,
                   v.active AND m.active AND b.active AS active
            FROM vehicle_variants v JOIN vehicle_models m ON m.id = v.model_id JOIN vehicle_brands b ON b.id = m.brand_id
            """;

    private final JdbcClient jdbc;

    Catalogue(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Model activeModel(UUID variantId) {
        return jdbc.sql(SELECT + "WHERE v.id = ?").param(variantId).query(Model.class).optional().filter(Model::active)
                .orElseThrow(() -> invalid("VARIANT_UNKNOWN", "Choose a vehicle from the list."));
    }

    public Map<UUID, Model> models(Collection<UUID> variantIds) {
        return variantIds.isEmpty() ? Map.of() : jdbc.sql(SELECT + "WHERE v.id IN (:ids)").param("ids", variantIds).query(Model.class).list().stream()
                .collect(Collectors.toMap(Model::variantId, model -> model));
    }

    /**
     * The search category for a real number of seats: the one suggested for the variant when it fits, else the first that
     * fits, else the nearest.
     */
    public UUID categoryFor(UUID variantId, int seats) {
        return jdbc.sql("""
                SELECT c.id FROM vehicle_categories c WHERE c.active
                ORDER BY greatest(c.min_passenger_seats - :seats, :seats - c.max_passenger_seats, 0),
                  c.id IS DISTINCT FROM (SELECT suggested_category_id FROM vehicle_variants WHERE id = :variant), c.sort_order, c.code LIMIT 1
                """).param("seats", seats).param("variant", variantId).query(UUID.class).single();
    }

    public boolean hasCategory(UUID id) {
        return jdbc.sql("SELECT count(*) FROM vehicle_categories WHERE id = ?").param(id).query(Integer.class).single() == 1;
    }

    /** Refuses features that do not exist and values of the wrong kind. */
    public void checkFeatures(Map<UUID, String> values) {
        if (values.isEmpty()) {
            return;
        }
        var types = jdbc.sql("SELECT id, value_type FROM vehicle_features WHERE active AND id IN (:ids)").param("ids", values.keySet())
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getString("value_type"))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
        values.forEach((id, value) -> {
            var fits = switch (types.getOrDefault(id, "")) {
                case "BOOLEAN" -> value.equals("true");
                case "NUMBER" -> value.matches("[0-9]{1,6}");
                case "TEXT" -> !value.isBlank() && value.length() <= 100;
                default -> false;
            };
            if (!fits) {
                throw invalid("FEATURE_WRONG", "Check the features of the vehicle.");
            }
        });
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
