package app.marketplace.carsharing;

import app.marketplace.carsharing.CarOwnerDto.CheckStatus;
import app.marketplace.carsharing.CarOwnerDto.Decision;
import app.marketplace.common.Checks;
import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.security.CurrentUser;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;

/** One kind of check, of owners or of cars. Both have the same steps, and every step goes into the history. */
final class CheckRecords {

    record Entry(UUID id, UUID ownerId, CheckStatus status, String message, Integer maxSharedSeats, Instant submittedAt) {}

    private final JdbcClient jdbc;
    private final String table;
    private final String key;
    private final boolean cars;

    private CheckRecords(JdbcClient jdbc, String table, String key, boolean cars) {
        this.jdbc = jdbc;
        this.table = table;
        this.key = key;
        this.cars = cars;
    }

    static CheckRecords owners(JdbcClient jdbc) {
        return new CheckRecords(jdbc, "cs_owner_profiles", "owner_id", false);
    }

    static CheckRecords cars(JdbcClient jdbc) {
        return new CheckRecords(jdbc, "cs_vehicle_approvals", "vehicle_id", true);
    }

    Optional<Entry> find(UUID id) {
        return jdbc.sql("SELECT * FROM %s WHERE %s = ?".formatted(table, key)).param(id).query(this::entry).optional();
    }

    /** Two people who change the same record take turns. */
    Optional<Entry> lock(UUID id) {
        return jdbc.sql("SELECT * FROM %s WHERE %s = ? FOR UPDATE".formatted(table, key)).param(id).query(this::entry).optional();
    }

    List<Entry> ofOwner(UUID ownerId) {
        return jdbc.sql("SELECT * FROM %s WHERE owner_id = ? ORDER BY submitted_at, %s".formatted(table, key)).param(ownerId).query(this::entry).list();
    }

    /** Those that wait come first, the oldest at the top. */
    List<Entry> list() {
        return jdbc.sql("SELECT * FROM %s ORDER BY status <> 'PENDING', submitted_at LIMIT 500".formatted(table)).query(this::entry).list();
    }

    Waiting waiting() {
        return jdbc.sql("SELECT count(*), min(submitted_at) FROM %s WHERE status = 'PENDING'".formatted(table))
                .query((row, n) -> new Waiting(row.getInt(1), instant(row, "min"))).single();
    }

    /** Sends something for a check, the first time or again after an answer. */
    void submit(UUID id, UUID ownerId) {
        var before = lock(id).map(Entry::status).orElse(null);
        Checks.requirePossible(before == null || before == CheckStatus.MORE_INFO || before == CheckStatus.REJECTED);
        // Two quick clicks: the second one changes nothing.
        var saved = jdbc.sql((cars
                ? "INSERT INTO cs_vehicle_approvals AS c (vehicle_id, owner_id) VALUES (:id, :owner) ON CONFLICT (vehicle_id)"
                : "INSERT INTO cs_owner_profiles AS c (owner_id) VALUES (:id) ON CONFLICT (owner_id)") + """
                 DO UPDATE SET status = 'PENDING', reason = NULL, decided_by = NULL, decided_at = NULL, submitted_at = now()
                WHERE c.status IN ('MORE_INFO','REJECTED')
                """).param("id", id).param("owner", ownerId).update();
        if (saved == 1) {
            history(id, ownerId, before, CheckStatus.PENDING, null, null);
        }
    }

    /** @param seats only for cars that are approved */
    CheckStatus decide(Entry before, Decision decision, String message, Integer seats) {
        var from = before.status();
        Checks.requirePossible(from == switch (decision) {
            case APPROVE, MORE_INFO, REJECT -> CheckStatus.PENDING;
            case SUSPEND -> CheckStatus.VERIFIED;
            case RESTORE -> CheckStatus.SUSPENDED;
        });
        var to = switch (decision) {
            case APPROVE, RESTORE -> CheckStatus.VERIFIED;
            case MORE_INFO -> CheckStatus.MORE_INFO;
            case REJECT -> CheckStatus.REJECTED;
            case SUSPEND -> CheckStatus.SUSPENDED;
        };
        if (to != CheckStatus.VERIFIED) {
            Checks.requireMessage(message);
        }
        var reason = to == CheckStatus.VERIFIED ? null : message.trim();
        if (seats != null) {
            jdbc.sql("UPDATE cs_vehicle_approvals SET max_shared_seats = ? WHERE vehicle_id = ?").params(seats, before.id()).update();
        }
        jdbc.sql("UPDATE %s SET status = ?, reason = ?, decided_by = ?, decided_at = now() WHERE %s = ?".formatted(table, key))
                .params(to.name(), reason, CurrentUser.id(), before.id()).update();
        history(before.id(), before.ownerId(), from, to, reason, CurrentUser.id());
        return to;
    }

    List<HistoryEntry> history(UUID id) {
        return jdbc.sql("""
                SELECT h.from_status, h.to_status, h.reason, coalesce(u.full_name, u.email) AS name, h.created_at
                FROM cs_check_history h LEFT JOIN users u ON u.id = h.decided_by WHERE %s ORDER BY h.id DESC
                """.formatted(cars ? "h.vehicle_id = ?" : "h.owner_id = ? AND h.vehicle_id IS NULL")).param(id)
                .query((row, n) -> new HistoryEntry(
                        row.getString("from_status"), row.getString("to_status"), row.getString("reason"), row.getString("name"),
                        instant(row, "created_at"))).list();
    }

    private void history(UUID id, UUID ownerId, CheckStatus from, CheckStatus to, String reason, UUID admin) {
        jdbc.sql("INSERT INTO cs_check_history (owner_id, vehicle_id, from_status, to_status, reason, decided_by) VALUES (?, ?, ?, ?, ?, ?)")
                .params(ownerId, cars ? id : null, from == null ? null : from.name(), to.name(), reason, admin).update();
    }

    private Entry entry(ResultSet row, int n) throws SQLException {
        return new Entry(
                row.getObject(key, UUID.class), row.getObject("owner_id", UUID.class), CheckStatus.valueOf(row.getString("status")),
                row.getString("reason"), cars ? row.getObject("max_shared_seats", Integer.class) : null, instant(row, "submitted_at"));
    }

    private static Instant instant(ResultSet row, String column) throws SQLException {
        var time = row.getObject(column, OffsetDateTime.class);
        return time == null ? null : time.toInstant();
    }
}
