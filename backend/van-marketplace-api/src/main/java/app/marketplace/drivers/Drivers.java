package app.marketplace.drivers;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What other modules may ask about drivers. */
@Service
@Transactional(readOnly = true)
public class Drivers {

    public record Driver(
            UUID id, UUID ownerId, UUID userId, String fullName, String phone, String verificationStatus, DriverState state,
            LocalDate licenceExpiresOn) {

        /** Approved, not suspended and with a licence that is valid on this day. Leave is a separate question. */
        public boolean mayDriveOn(LocalDate day) {
            return verificationStatus.equals("VERIFIED") && state != DriverState.SUSPENDED && state != DriverState.INACTIVE
                    && licenceExpiresOn != null && !licenceExpiresOn.isBefore(day);
        }
    }

    static final String SELECT = """
            SELECT d.*, EXISTS (SELECT 1 FROM driver_unavailability u WHERE u.driver_id = d.id AND u.period @> now()) AS away FROM drivers d
            """;

    private final JdbcClient jdbc;
    private final ZoneId zone;

    Drivers(JdbcClient jdbc, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.zone = properties.timeZone();
    }

    public LocalDate today() {
        return LocalDate.now(zone);
    }

    public Optional<Driver> find(UUID id) {
        return jdbc.sql(SELECT + "WHERE d.id = ?").param(id).query(Drivers::driver).optional();
    }

    public List<Driver> ofOwner(UUID ownerId) {
        return jdbc.sql(SELECT + "WHERE d.owner_id = ? ORDER BY d.account_status = 'INACTIVE', d.full_name").param(ownerId)
                .query(Drivers::driver).list();
    }

    /** The driver records of one login. */
    public List<Driver> ofUser(UUID userId) {
        return jdbc.sql(SELECT + "WHERE d.user_id = ?").param(userId).query(Drivers::driver).list();
    }

    public Map<UUID, Driver> byId(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql(SELECT + "WHERE d.id IN (:ids)").param("ids", ids).query(Drivers::driver).list().stream()
                .collect(Collectors.toMap(Driver::id, driver -> driver));
    }

    /** The key of the newest photo that was approved, for {@code Pictures}. */
    public Optional<String> photo(UUID id) {
        return jdbc.sql("""
                SELECT storage_key FROM driver_documents WHERE driver_id = ? AND document_type = 'PHOTO' AND status = 'ACCEPTED'
                ORDER BY created_at DESC, id LIMIT 1
                """).param(id).query(String.class).optional();
    }

    /** Drivers of a company who have a day off in this period. */
    public Set<UUID> away(UUID ownerId, OffsetDateTime from, OffsetDateTime until) {
        return Set.copyOf(jdbc.sql("""
                SELECT DISTINCT u.driver_id FROM driver_unavailability u JOIN drivers d ON d.id = u.driver_id
                WHERE d.owner_id = ? AND u.period && tstzrange(?, ?)
                """).params(ownerId, from, until).query(UUID.class).list());
    }

    /** A driver of another company looks the same as one that does not exist. */
    public Driver ofOwner(UUID ownerId, UUID id) {
        return find(id).filter(driver -> driver.ownerId().equals(ownerId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "DRIVER_NOT_FOUND", "There is no such driver."));
    }

    static Driver driver(ResultSet row, int n) throws SQLException {
        return new Driver(
                row.getObject("id", UUID.class), row.getObject("owner_id", UUID.class), row.getObject("user_id", UUID.class),
                row.getString("full_name"), row.getString("phone"), row.getString("verification_status"),
                switch (row.getString("account_status")) {
                    case "SUSPENDED" -> DriverState.SUSPENDED;
                    case "INACTIVE" -> DriverState.INACTIVE;
                    default -> row.getBoolean("away") ? DriverState.UNAVAILABLE : DriverState.AVAILABLE;
                },
                row.getObject("licence_expires_on", LocalDate.class));
    }
}
