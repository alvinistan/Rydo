package app.marketplace.locations;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.PlaceDto.StopInput;
import app.marketplace.locations.PlaceDto.StopView;
import app.marketplace.owners.Owners;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Pickup and drop-off points that a company adds for itself. */
@Service
@Transactional
class CompanyStops {

    private static final int STOPS_PER_COMPANY = 200;
    private static final String SELECT = """
            SELECT l.id, l.parent_id AS town_id, p.name_en AS town_en, p.name_ta AS town_ta, p.name_si AS town_si, l.name_en AS name,
                   ST_Y(l.geo::geometry) AS latitude, ST_X(l.geo::geometry) AS longitude, l.geo_source AS position_source, l.active
            FROM locations l JOIN locations p ON p.id = l.parent_id WHERE l.owner_id = :owner\s""";

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Places places;
    private final AuditRecorder audit;

    CompanyStops(JdbcClient jdbc, Owners owners, Places places, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.places = places;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    List<StopView> list() {
        return jdbc.sql(SELECT + "ORDER BY p.name_en, l.name_en").param("owner", owners.current().id()).query(StopView.class).list();
    }

    StopView create(StopInput input) {
        var owner = owners.currentForChange().id();
        if (jdbc.sql("SELECT count(*) FROM locations WHERE owner_id = ?").param(owner).query(Integer.class).single() >= STOPS_PER_COMPANY) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_STOPS", "Your company has the most stops possible. Change one that you no longer use.");
        }
        return save(owner, null, input);
    }

    StopView update(UUID id, StopInput input) {
        var owner = owners.currentForChange().id();
        get(owner, id);
        return save(owner, id, input);
    }

    private StopView save(UUID owner, UUID id, StopInput input) {
        var town = places.usable(input.townId());
        if (!town.type().equals("TOWN")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "PLACE_UNKNOWN", "Choose the town of the stop from the list.");
        }
        if ((input.latitude() == null) != (input.longitude() == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "POSITION_INCOMPLETE", "A position needs both numbers.");
        }
        var own = input.latitude() != null;
        var sql = id == null
                ? """
                  INSERT INTO locations (parent_id, owner_id, location_type, name_en, geo, geo_source, active)
                  VALUES (:town, :owner, 'STOP', :name, ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography, :source, :active)
                  RETURNING id"""
                : """
                  UPDATE locations SET parent_id = :town, name_en = :name, active = :active, geo_source = :source,
                    geo = ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography
                  WHERE id = :id AND owner_id = :owner RETURNING id""";
        UUID saved;
        try {
            saved = jdbc.sql(sql).param("id", id).param("town", town.id()).param("owner", owner).param("name", input.name().strip())
                    .param("latitude", own ? input.latitude() : town.latitude()).param("longitude", own ? input.longitude() : town.longitude())
                    .param("source", own ? "COMPANY" : "TOWN").param("active", input.active())
                    .query(UUID.class).single();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "PLACE_EXISTS", "There is already a place with this name there.");
        }
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", id == null ? "CREATE" : "UPDATE", "LOCATION", saved, null, null));
        return get(owner, saved);
    }

    private StopView get(UUID owner, UUID id) {
        return jdbc.sql(SELECT + "AND l.id = :id").param("owner", owner).param("id", id).query(StopView.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PLACE_NOT_FOUND", "There is no such place."));
    }
}
