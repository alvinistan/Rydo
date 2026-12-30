package app.marketplace.locations;

import app.marketplace.common.error.ApiException;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What other modules may ask about places. */
@Service
@Transactional(readOnly = true)
public class Places {

    /** Where a trip can start, stop or end. The area is the town or district around it. */
    public record Place(
            UUID id, String type, String nameEn, String nameTa, String nameSi, String areaEn, String areaTa, String areaSi,
            double latitude, double longitude, UUID ownerId, boolean active) {

        public Name name() {
            return new Name(id, nameEn, nameTa, nameSi);
        }
    }

    @Schema(name = "PlaceName")
    public record Name(@NotNull UUID id, @NotNull String nameEn, String nameTa, String nameSi) {}

    /** Somebody who asks for a place also accepts a stop this near. */
    private static final int WALKING_METRES = 6_000;

    static final String SELECT = """
            SELECT l.id, l.location_type AS type, l.name_en, l.name_ta, l.name_si,
                   p.name_en AS area_en, p.name_ta AS area_ta, p.name_si AS area_si,
                   ST_Y(l.geo::geometry) AS latitude, ST_X(l.geo::geometry) AS longitude, l.owner_id, l.active
            FROM locations l JOIN locations p ON p.id = l.parent_id
            """;

    private final JdbcClient jdbc;

    Places(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Map<UUID, Place> byId(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql(SELECT + "WHERE l.geo IS NOT NULL AND l.id IN (:ids)").param("ids", ids)
                .query(Place.class).list().stream().collect(Collectors.toMap(Place::id, place -> place));
    }

    /** The place, the town around it or the places in it, and what is near. Also stops of companies. */
    public List<UUID> around(UUID id) {
        return jdbc.sql("""
                SELECT l.id FROM locations l JOIN locations asked ON asked.id = :id
                WHERE l.geo IS NOT NULL AND (l.id = asked.id OR l.parent_id = asked.id AND asked.location_type = 'TOWN'
                  OR l.id = asked.parent_id OR ST_DWithin(l.geo, asked.geo, :metres))
                """).param("id", id).param("metres", WALKING_METRES).query(UUID.class).list();
    }

    /** A place that anybody may use. */
    public Place usable(UUID id) {
        return usable(id, null);
    }

    /** A place that anybody or this company may use. */
    public Place usable(UUID id, UUID ownerId) {
        var place = byId(List.of(id)).get(id);
        if (place == null || !place.active() || (place.ownerId() != null && !place.ownerId().equals(ownerId))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "PLACE_UNKNOWN", "Choose a place from the list.");
        }
        return place;
    }
}
