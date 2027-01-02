package app.marketplace.audit;

import app.marketplace.common.audit.AuditNames;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/** What was changed, by whom and why, newest first. It joins what people did with the changes of state of trips, bookings and money. */
@Service
@Transactional(readOnly = true)
class AuditLog {

    static final ZoneId ZONE = ZoneId.of("Asia/Colombo");
    private static final int PAGE = 50;
    private static final int MOST_IN_FILE = 10_000;
    private static final DateTimeFormatter IN_FILE = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss").withZone(ZONE);

    @Schema(name = "AuditGroup", enumAsRef = true)
    enum Group {
        BANK_ACCOUNTS("BANK_ACCOUNT"),
        CHECKS("OWNER", "DRIVER", "VEHICLE", "CAR_OWNER", "SHARED_CAR", "MODEL_REQUEST"),
        MONEY("PAYMENT", "REFUND", "SETTLEMENT", "PAYOUT", "PAYOUT_FILE", "PAYOUT_HOLD", "GATEWAY_DEPOSIT", "CHARGE"),
        TRIPS("TRIP", "BOOKING", "PRIVATE_HIRE", "SCHEDULED_SERVICE", "CAR_TRIP", "CAR_TRIP_PLAN", "CAR_BOOKING", "CAR_REVIEW"),
        SETTINGS(
                "BUSINESS_RULE", "LOCATION", "ROUTE", "CAR_SHARING", "CS_APPROVAL", "VEHICLE_BRAND", "VEHICLE_MODEL", "VEHICLE_VARIANT", "VEHICLE_CATEGORY",
                "VEHICLE_FEATURE", "PASSENGER_RELEASE_SETTINGS"),
        PEOPLE("USER", "EMERGENCY_CONTACT", "EMERGENCY_PHONE", "HELP", "REVIEW", "AUDIT_LOG");

        private final Set<String> types;

        Group(String... types) {
            this.types = Set.of(types);
        }
    }

    /** @param text a person, a booking, a vehicle, a trip or a company */
    record Filter(String text, Group group, LocalDate from, LocalDate to) {}

    @Schema(name = "AuditEntry", description = "One change. The states hold only what matters for it, with personal data masked")
    record Entry(
            @NotNull String id, @NotNull Instant at, @Schema(description = "Missing when the system did it") String actor, String actorRole,
            @NotNull String type, @NotNull @Schema(description = "STATUS for a change of state") String action, String name, String reason,
            Map<String, Object> before, Map<String, Object> after) {}

    @Schema(name = "AuditPage")
    record Page(@NotNull List<Entry> entries, @Schema(description = "Pass it as before to get older entries. Missing at the end") String next) {}

    private record Row(
            String source, long id, Instant createdAt, UUID actorId, String actorRole, String action, String entityType, UUID entityId, String beforeState,
            String afterState, String reason) {

        String key() {
            return createdAt + "~" + source + "~" + id;
        }
    }

    /** Both logs carry the time of their transaction. A change of state that is also in the first log is shown once, with its reason.
     * A decision answers with the record, which is not a view of its own. */
    private static final String ROWS = """
            SELECT * FROM (
              (SELECT 'A' AS source, a.id, a.created_at, a.actor_id, a.actor_role, a.action, a.entity_type, a.entity_id, a.before_state::text, a.after_state::text,
                 coalesce(a.after_state ->> 'reason', (SELECT s.reason FROM status_history s
                   WHERE s.entity_type = a.entity_type AND s.entity_id = a.entity_id AND s.created_at = a.created_at ORDER BY s.id LIMIT 1)) AS reason
               FROM audit_logs a WHERE %1$s AND NOT (a.action = 'VIEW' AND EXISTS (
                 SELECT 1 FROM audit_logs l WHERE l.entity_type = a.entity_type AND l.entity_id = a.entity_id AND l.created_at = a.created_at AND l.action <> 'VIEW'))
               ORDER BY a.created_at DESC, a.id DESC LIMIT :most)
              UNION ALL
              (SELECT 'S', a.id, a.created_at, a.actor_id, NULL, 'STATUS', a.entity_type, a.entity_id,
                 jsonb_strip_nulls(jsonb_build_object('status', a.from_status))::text, jsonb_build_object('status', a.to_status)::text, a.reason
               FROM status_history a WHERE %2$s AND NOT EXISTS (
                 SELECT 1 FROM audit_logs l WHERE l.entity_type = a.entity_type AND l.entity_id = a.entity_id AND l.created_at = a.created_at)
               ORDER BY a.created_at DESC, a.id DESC LIMIT :most)
            ) entries ORDER BY created_at DESC, source DESC, id DESC LIMIT :most
            """;

    private final JdbcClient jdbc;
    private final JsonMapper json;
    private final AuditRecorder audit;
    private final List<AuditNames> names;

    AuditLog(JdbcClient jdbc, JsonMapper json, AuditRecorder audit, List<AuditNames> names) {
        this.jdbc = jdbc;
        this.json = json;
        this.audit = audit;
        this.names = names;
    }

    Page page(Filter filter, String before) {
        var rows = rows(filter, before, PAGE + 1);
        var shown = rows.subList(0, Math.min(PAGE, rows.size()));
        return new Page(entries(shown), rows.size() > PAGE ? shown.getLast().key() : null);
    }

    /** Taking the log out of the system is itself written to the log. */
    @Transactional
    public String file(Filter filter) {
        var lines = new ArrayList<>(List.of("Time in Sri Lanka,Who,Role,About,Name,Action,Reason,Before,After"));
        for (var one : entries(rows(filter, null, MOST_IN_FILE))) {
            lines.add(java.util.stream.Stream.of(
                            IN_FILE.format(one.at()), one.actor() == null ? "System" : one.actor(), one.actorRole(), one.type(), one.name(), one.action(), one.reason(),
                            one.before() == null ? null : json.writeValueAsString(one.before()), one.after() == null ? null : json.writeValueAsString(one.after()))
                    .map(AuditLog::cell).collect(Collectors.joining(",")));
        }
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "DOWNLOAD", "AUDIT_LOG", null, null, Map.of("entries", lines.size() - 1)));
        // The mark tells spreadsheet programs that names are in UTF-8.
        return "\uFEFF" + String.join("\r\n", lines) + "\r\n";
    }

    /** Names come from people, so none may act as a formula when the file is opened in a spreadsheet. */
    private static String cell(String text) {
        var given = Objects.requireNonNullElse(text, "");
        var safe = !given.isEmpty() && "=+-@\t\r".indexOf(given.charAt(0)) >= 0 ? "'" + given : given;
        return safe.matches("[^\",\r\n]*") ? safe : "\"" + safe.replace("\"", "\"\"") + "\"";
    }

    private List<Row> rows(Filter filter, String before, int most) {
        var where = new ArrayList<>(List.of("true"));
        var params = new HashMap<String, Object>(Map.of("most", most));
        if (filter.group() != null) {
            where.add("a.entity_type IN (:types)");
            params.put("types", filter.group().types);
        }
        if (filter.from() != null) {
            where.add("a.created_at >= :from");
            params.put("from", start(filter.from()));
        }
        if (filter.to() != null) {
            where.add("a.created_at < :to");
            params.put("to", start(filter.to().plusDays(1)));
        }
        if (filter.text() != null && !filter.text().isBlank()) {
            var found = names.stream().flatMap(one -> one.find(filter.text()).stream()).collect(Collectors.toSet());
            if (found.isEmpty()) {
                return List.of();
            }
            where.add("(a.entity_id IN (:found) OR a.actor_id IN (:found))");
            params.put("found", found);
        }
        var all = String.join(" AND ", where);
        var acts = all;
        var states = all;
        if (before != null) {
            var key = before.split("~");
            try {
                params.put("time", OffsetDateTime.ofInstant(Instant.parse(key[0]), ZoneOffset.UTC));
                params.put("source", key[1]);
                params.put("id", Long.parseLong(key[2]));
            } catch (RuntimeException e) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "PLACE_IN_LIST_UNKNOWN", "This place in the list is not known.");
            }
            var older = " AND a.created_at <= :time AND (a.created_at, '%s'::text, a.id) < (:time, :source, :id)";
            acts += older.formatted("A");
            states += older.formatted("S");
        }
        return jdbc.sql(ROWS.formatted(acts, states)).params(params).query(Row.class).list();
    }

    private static OffsetDateTime start(LocalDate day) {
        return day.atStartOfDay(ZONE).toOffsetDateTime();
    }

    private List<Entry> entries(Collection<Row> rows) {
        var ids = new HashMap<String, Set<UUID>>();
        for (var row : rows) {
            if (row.entityId() != null) {
                ids.computeIfAbsent(row.entityType(), type -> new java.util.HashSet<>()).add(row.entityId());
            }
        }
        var known = new HashMap<String, Map<UUID, String>>();
        for (var one : names) {
            one.types().stream().filter(ids::containsKey).forEach(type -> known.put(type, one.of(ids.get(type))));
        }
        var people = names.stream().filter(one -> one.types().contains("USER")).findFirst().orElseThrow()
                .of(rows.stream().map(Row::actorId).filter(Objects::nonNull).collect(Collectors.toSet()));
        return rows.stream().map(row -> new Entry(
                row.key(), row.createdAt(), row.actorId() == null ? null : people.get(row.actorId()), row.actorRole(), row.entityType(), row.action(),
                row.entityId() == null ? null : known.getOrDefault(row.entityType(), Map.of()).get(row.entityId()), row.reason(), state(row.beforeState()), state(row.afterState()))).toList();
    }

    private Map<String, Object> state(String text) {
        return text == null ? null : json.readValue(text, new TypeReference<Map<String, Object>>() {});
    }
}
