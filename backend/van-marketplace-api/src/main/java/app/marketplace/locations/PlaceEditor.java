package app.marketplace.locations;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.PlaceDto.AdminPlaceView;
import app.marketplace.locations.PlaceDto.AdminPlaces;
import app.marketplace.locations.PlaceDto.AreaView;
import app.marketplace.locations.PlaceDto.PlaceInput;
import app.marketplace.locations.PlaceDto.PlaceType;
import app.marketplace.locations.PlaceDto.PositionSource;
import app.marketplace.owners.Owners;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Admin changes to places. Nothing is deleted, because trips refer to it: a place is switched off instead. */
@Service
@Transactional
class PlaceEditor {

    private record Row(
            UUID id, String type, UUID parentId, String parentName, String nameEn, String nameTa, String nameSi, String aliases,
            double latitude, double longitude, String positionSource, boolean featured, boolean active, UUID ownerId) {}

    private static final String SELECT = """
            SELECT l.id, l.location_type AS type, l.parent_id, p.name_en AS parent_name, l.name_en, l.name_ta, l.name_si, l.aliases,
                   ST_Y(l.geo::geometry) AS latitude, ST_X(l.geo::geometry) AS longitude, l.geo_source AS position_source,
                   l.featured, l.active, l.owner_id
            FROM locations l JOIN locations p ON p.id = l.parent_id WHERE l.geo IS NOT NULL\s""";

    private final JdbcClient jdbc;
    private final Owners owners;
    private final AuditRecorder audit;

    PlaceEditor(JdbcClient jdbc, Owners owners, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    AdminPlaces everything() {
        var rows = jdbc.sql(SELECT + "ORDER BY p.name_en, l.location_type <> 'TOWN', l.name_en").query(Row.class).list();
        var names = owners.names(rows.stream().map(Row::ownerId).filter(Objects::nonNull).distinct().toList());
        var areas = jdbc.sql("SELECT id, location_type AS type, name_en AS name FROM locations WHERE location_type IN ('DISTRICT','TOWN') ORDER BY name_en")
                .query(AreaView.class).list();
        return new AdminPlaces(rows.stream().map(row -> view(row, names)).toList(), areas);
    }

    AdminPlaceView save(UUID id, PlaceInput in) {
        var before = id == null ? null : find(id);
        if (before != null && !before.type().equals(in.type().name())) {
            throw invalid("FIELD_CANNOT_CHANGE", "The kind of place cannot be changed. Add a new place and switch this one off.");
        }
        if ((in.type() == PlaceType.STOP) != (before != null && before.ownerId() != null)) {
            throw invalid("STOP_NEEDS_COMPANY", "Only companies add their own stops.");
        }
        var parent = jdbc.sql("SELECT location_type FROM locations WHERE id = ?").param(in.parentId()).query(String.class).optional().orElse("");
        if (!parent.equals("DISTRICT") && (in.type() == PlaceType.TOWN || !parent.equals("TOWN"))) {
            throw invalid("PLACE_AREA_WRONG", "A town belongs to a district. Other places belong to a town or a district.");
        }
        var moved = before == null || before.latitude() != in.latitude() || before.longitude() != in.longitude();
        var source = moved || in.positionChecked() ? "ADMIN" : before.positionSource();
        var sql = id == null
                ? """
                  INSERT INTO locations (location_type, parent_id, name_en, name_ta, name_si, aliases, geo, geo_source, featured, active)
                  VALUES (:type, :parent, :en, :ta, :si, :aliases, ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography,
                    :source, :featured, :active) RETURNING id"""
                : """
                  UPDATE locations SET parent_id = :parent, name_en = :en, name_ta = :ta, name_si = :si, aliases = :aliases,
                    geo = ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography, geo_source = :source,
                    featured = :featured, active = :active WHERE id = :id RETURNING id""";
        UUID saved;
        try {
            saved = jdbc.sql(sql).param("id", id).param("type", in.type().name()).param("parent", in.parentId())
                    .param("en", in.nameEn().strip()).param("ta", trimToNull(in.nameTa())).param("si", trimToNull(in.nameSi()))
                    .param("aliases", Objects.requireNonNullElse(trimToNull(in.aliases()), ""))
                    .param("latitude", in.latitude()).param("longitude", in.longitude()).param("source", source)
                    .param("featured", in.featured()).param("active", in.active()).query(UUID.class).single();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "PLACE_EXISTS", "There is already a place with this name there.");
        }
        var after = find(saved);
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", id == null ? "CREATE" : "UPDATE", "LOCATION", saved, before == null ? null : state(before), state(after)));
        return view(after, after.ownerId() == null ? Map.of() : owners.names(List.of(after.ownerId())));
    }

    private Row find(UUID id) {
        return jdbc.sql(SELECT + "AND l.id = ?").param(id).query(Row.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PLACE_NOT_FOUND", "There is no such place."));
    }

    private static AdminPlaceView view(Row r, Map<UUID, String> companies) {
        return new AdminPlaceView(
                r.id(), PlaceType.valueOf(r.type()), r.parentId(), r.parentName(), r.nameEn(), r.nameTa(), r.nameSi(), r.aliases(),
                r.latitude(), r.longitude(), PositionSource.valueOf(r.positionSource()), r.featured(), r.active(),
                r.ownerId() == null ? null : companies.get(r.ownerId()));
    }

    private static Map<String, Object> state(Row r) {
        return Map.of(
                "parent", r.parentName(), "nameEn", r.nameEn(), "nameTa", Objects.requireNonNullElse(r.nameTa(), ""),
                "nameSi", Objects.requireNonNullElse(r.nameSi(), ""), "aliases", r.aliases(), "latitude", r.latitude(),
                "longitude", r.longitude(), "positionSource", r.positionSource(), "featured", r.featured(), "active", r.active());
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    private static String trimToNull(String text) {
        return text == null || text.isBlank() ? null : text.strip();
    }
}
