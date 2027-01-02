package app.marketplace.businessrules;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.users.Accounts;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Changes to business rules. A change never edits a rule: it adds a new one with its own start, and the rule before it
 * ends there. The database checks the values and refuses starts in the past.
 */
@Service
@Transactional
class BusinessRuleAdmin {

    /** Fields each rule must have, and those it may have. */
    private enum Key {
        COMMISSION(Set.of("percent"), Set.of()),
        CANCELLATION(Set.of("steps"), Set.of()),
        PAYOUT(Set.of("frequency", "minimumAmount", "hoursAfterTrip", "automatic"), Set.of("weekday", "dayOfMonth")),
        CASH_PAYMENT(Set.of("enabled"), Set.of()),
        EXTRA_CHARGES(Set.of("enabled", "limits"), Set.of()),
        PASSENGER_CHANGES(Set.of("moveAllowed", "moveUntilHours", "holdAllowed", "holdUntilHours", "tokenMonths"), Set.of()),
        TRANSFER_DEADLINE(Set.of("hoursBeforeDeparture"), Set.of()),
        TRANSFER_DIFFERENCE(Set.of("method"), Set.of("platformPercent", "firstCompanyPercent")),
        TRANSFER_REFUSAL(Set.of("allowed", "refundPercent", "offerOtherTrip", "answerUntilHours", "withoutAnswer"), Set.of()),
        CS_SEAT_PRICE(Set.of(), Set.of("minimum", "maximum")),
        CS_PASSENGER_FEE(Set.of("amount"), Set.of()),
        CS_SEAT_HOLD(Set.of("minutes"), Set.of()),
        CS_DETOUR(Set.of("maxKm"), Set.of());

        final Set<String> needed;
        final Set<String> optional;

        Key(Set<String> needed, Set<String> optional) {
            this.needed = needed;
            this.optional = optional;
        }
    }

    enum Scope {
        EVERYONE, SEAT_RESERVATION, FULL_VAN_HIRE, CAR_SHARING;

        List<String> products() {
            return switch (this) {
                case EVERYONE -> java.util.Collections.singletonList(null);
                case SEAT_RESERVATION -> List.of("RETURN_TRIP", "SCHEDULED");
                case FULL_VAN_HIRE -> List.of("PRIVATE_HIRE");
                case CAR_SHARING -> List.of("CAR_SHARING");
            };
        }
    }

    enum Status { CURRENT, PLANNED, ENDED }

    @Schema(name = "BusinessRule")
    record RuleView(
            @NotNull UUID id, @NotNull String key, @Schema(description = "Set when the rule is for one company only") UUID ownerId, String ownerName, String productType, @NotNull Map<String, Object> value, @NotNull Instant startsAt,
            Instant endsAt, @NotNull Status status, @Schema(description = "Empty for the starting rules") String changedBy, String reason) {}

    @Schema(name = "BusinessRuleChange")
    record Change(@NotNull String key, @NotNull Map<String, Object> value) {}

    @Schema(name = "BusinessRuleChanges")
    record Changes(
            @NotNull Scope scope, @Schema(description = "For one company only. It wins over every general rule") UUID ownerId,
            @Schema(description = "In Sri Lanka time. Today means from now on") @NotNull LocalDate startsOn,
            @NotEmpty @Size(max = 20) List<@Valid @NotNull Change> changes, @Size(max = 300) String reason) {}

    private record Row(UUID id, String key, UUID ownerId, String productType, String value, Instant startsAt, Instant endsAt, UUID createdBy, String reason) {}

    private static final String SELECT = """
            SELECT id, rule_key, owner_id, product_type, value::text AS value, lower(effective) AS starts_at, upper(effective) AS ends_at,
                   created_by, reason
            FROM business_rules WHERE true\s""";

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final Owners owners;
    private final AuditRecorder audit;
    private final JsonMapper json;
    private final ZoneId zone;

    BusinessRuleAdmin(JdbcClient jdbc, Accounts accounts, Owners owners, AuditRecorder audit, JsonMapper json, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.owners = owners;
        this.audit = audit;
        this.json = json;
        this.zone = properties.timeZone();
    }

    /** Settings that the platform no longer has stay in the table, but nobody needs to see them. */
    @Transactional(readOnly = true)
    List<RuleView> all() {
        var rows = jdbc.sql(SELECT + "AND rule_key IN (:known) ORDER BY rule_key, owner_id NULLS FIRST, product_type NULLS FIRST, lower(effective) DESC")
                .param("known", Arrays.stream(Key.values()).map(Key::name).toList()).query(BusinessRuleAdmin::row).list();
        var names = accounts.names(rows.stream().map(Row::createdBy).filter(Objects::nonNull).distinct().toList());
        var companies = owners.names(rows.stream().map(Row::ownerId).filter(Objects::nonNull).distinct().toList());
        var now = Instant.now();
        return rows.stream().map(r -> new RuleView(
                r.id(), r.key(), r.ownerId(), r.ownerId() == null ? null : companies.get(r.ownerId()), r.productType(), value(r.value()), r.startsAt(), r.endsAt(),
                r.startsAt().isAfter(now) ? Status.PLANNED : r.endsAt() == null || r.endsAt().isAfter(now) ? Status.CURRENT : Status.ENDED,
                r.createdBy() == null ? null : names.get(r.createdBy()), r.reason())).toList();
    }

    void change(Changes input) {
        var today = LocalDate.now(zone);
        if (input.startsOn().isBefore(today)) {
            throw invalid("RULE_IN_THE_PAST", "A rule cannot start in the past.");
        }
        if (input.ownerId() != null && owners.find(input.ownerId()).isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "COMPANY_NOT_FOUND", "There is no such company.");
        }
        lock();
        var start = input.startsOn().equals(today) ? databaseTime() : input.startsOn().atStartOfDay(zone).toInstant();
        for (var change : input.changes()) {
            checkFields(change);
            checkScope(change.key(), input.scope(), input.ownerId() != null);
            for (var product : input.scope().products()) {
                add(change, input.ownerId(), product, start, input.reason());
            }
        }
        if (input.changes().stream().anyMatch(change -> change.key().startsWith("TRANSFER_"))) {
            checkTimeToAnswer(start);
        }
    }

    /** A planned rule disappears. A running rule for one company or service ends now, and the general rule applies again. */
    void remove(UUID id) {
        lock();
        var rule = jdbc.sql(SELECT + "AND id = ?").param(id).query(BusinessRuleAdmin::row).optional().filter(row -> isKnown(row.key())).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "RULE_NOT_FOUND", "There is no such rule."));
        var now = databaseTime();
        if (rule.startsAt().isAfter(now)) {
            jdbc.sql("DELETE FROM business_rules WHERE id = ?").param(id).update();
            at(rule.key(), rule.ownerId(), rule.productType(), "upper(effective)", rule.startsAt()).ifPresent(before -> end(before.id(), rule.endsAt()));
        } else if (rule.endsAt() != null && !rule.endsAt().isAfter(now)) {
            throw invalid("RULE_ENDED", "This rule has ended already.");
        } else if (rule.ownerId() == null && (rule.productType() == null || rule.key().startsWith("CS_"))) {
            throw invalid("RULE_NEEDED", "This rule is always needed. Change it instead.");
        } else {
            end(id, now);
        }
        if (rule.key().startsWith("TRANSFER_")) {
            checkTimeToAnswer(rule.startsAt().isAfter(now) ? rule.startsAt() : now);
        }
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "REMOVE", "BUSINESS_RULE", id, state(rule), null));
    }

    private void add(Change change, UUID owner, String product, Instant start, String reason) {
        // A plan for the same day is replaced.
        var replaced = at(change.key(), owner, product, "lower(effective)", start);
        replaced.ifPresent(rule -> jdbc.sql("DELETE FROM business_rules WHERE id = ?").param(rule.id()).update());
        var running = jdbc.sql(SELECT + "AND rule_key = :key AND owner_id IS NOT DISTINCT FROM :owner AND product_type IS NOT DISTINCT FROM :product AND effective @> :start")
                .param("key", change.key()).param("owner", owner, java.sql.Types.OTHER).param("product", product, java.sql.Types.VARCHAR).param("start", utc(start))
                .query(BusinessRuleAdmin::row).optional();
        running.ifPresent(rule -> end(rule.id(), start));
        var next = jdbc.sql("""
                SELECT min(lower(effective)) FROM business_rules
                WHERE owner_id IS NOT DISTINCT FROM :owner AND rule_key = :key AND product_type IS NOT DISTINCT FROM :product AND lower(effective) > :start
                """)
                .param("key", change.key()).param("owner", owner, java.sql.Types.OTHER).param("product", product, java.sql.Types.VARCHAR).param("start", utc(start))
                .query(OffsetDateTime.class).optional().map(OffsetDateTime::toInstant).orElse(null);
        UUID id;
        try {
            id = jdbc.sql("""
                    INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason, created_by)
                    VALUES (:key, :owner, :product, CAST(:value AS jsonb), tstzrange(:start, :end), :reason, :admin) RETURNING id
                    """)
                    .param("key", change.key()).param("owner", owner, java.sql.Types.OTHER).param("product", product, java.sql.Types.VARCHAR)
                    .param("value", json.writeValueAsString(change.value()))
                    .param("start", utc(start)).param("end", utc(next), java.sql.Types.TIMESTAMP_WITH_TIMEZONE)
                    .param("reason", reason, java.sql.Types.VARCHAR).param("admin", CurrentUser.id())
                    .query(UUID.class).single();
        } catch (DataIntegrityViolationException e) {
            throw invalid("RULE_VALUE_INVALID", "The value of " + change.key() + " is not allowed.");
        }
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", "CHANGE", "BUSINESS_RULE", id, running.or(() -> replaced).map(this::state).orElse(null),
                state(new Row(id, change.key(), owner, product, json.writeValueAsString(change.value()), start, next, null, reason))));
    }

    /**
     * Somebody who is moved at the last moment must still have time to answer, in every company: one of the two times can be
     * the own rule of a company and the other one the general rule. Plans for later are checked when they are made.
     */
    private void checkTimeToAnswer(Instant start) {
        var tooLate = jdbc.sql("""
                SELECT EXISTS (
                  SELECT 1 FROM (SELECT DISTINCT owner_id FROM business_rules WHERE rule_key LIKE 'TRANSFER\\_%' AND effective @> :start) o,
                    unnest(ARRAY[NULL, 'RETURN_TRIP', 'SCHEDULED']) product
                  WHERE ((business_rule('TRANSFER_DEADLINE', o.owner_id, product, :start)).value->>'hoursBeforeDeparture')::numeric
                     <= ((business_rule('TRANSFER_REFUSAL', o.owner_id, product, :start)).value->>'answerUntilHours')::numeric)
                """).param("start", utc(start)).query(Boolean.class).single();
        if (tooLate) {
            throw invalid("RULE_NO_TIME_TO_ANSWER", "Passengers need time to answer: a move must end earlier than the time to answer.");
        }
    }

    private static boolean isKnown(String key) {
        return Arrays.stream(Key.values()).anyMatch(known -> known.name().equals(key));
    }

    private java.util.Optional<Row> at(String key, UUID owner, String product, String edge, Instant moment) {
        return jdbc.sql(SELECT + "AND rule_key = :key AND owner_id IS NOT DISTINCT FROM :owner AND product_type IS NOT DISTINCT FROM :product AND " + edge + " = :moment")
                .param("key", key).param("owner", owner, java.sql.Types.OTHER).param("product", product, java.sql.Types.VARCHAR).param("moment", utc(moment))
                .query(BusinessRuleAdmin::row).optional();
    }

    private void end(UUID id, Instant end) {
        jdbc.sql("UPDATE business_rules SET effective = tstzrange(lower(effective), :end) WHERE id = :id")
                .param("end", utc(end), java.sql.Types.TIMESTAMP_WITH_TIMEZONE).param("id", id).update();
    }

    /** Two admins who save at the same moment take turns. */
    private void lock() {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('business_rules'))").query((row, n) -> 1).single();
    }

    private Instant databaseTime() {
        return jdbc.sql("SELECT clock_timestamp()").query(OffsetDateTime.class).single().toInstant();
    }

    private static void checkFields(Change change) {
        Key key;
        try {
            key = Key.valueOf(change.key());
        } catch (IllegalArgumentException e) {
            throw invalid("RULE_UNKNOWN", "There is no rule " + change.key() + ".");
        }
        var extra = new TreeSet<>(change.value().keySet());
        extra.removeAll(key.needed);
        extra.removeAll(key.optional);
        if (!change.value().keySet().containsAll(key.needed) || !extra.isEmpty()) {
            throw invalid("RULE_VALUE_INVALID", "The value of " + key + " has missing or unknown fields.");
        }
    }

    /**
     * A payout covers all van trips of a company, only seats in vans can be moved, only hired vans have extra charges, and only seats can be moved or held. Car Sharing has its own payouts
     * and rules, and no cash. Extra charges and the changes by passengers are the same for all companies.
     */
    private static void checkScope(String key, Scope scope, boolean oneCompany) {
        var possible = oneCompany && (key.equals("EXTRA_CHARGES") || key.equals("PASSENGER_CHANGES")) ? false
                : key.startsWith("CS_") ? scope == Scope.CAR_SHARING
                : key.startsWith("TRANSFER_") ? scope == Scope.EVERYONE || scope == Scope.SEAT_RESERVATION
                : key.equals("EXTRA_CHARGES") || key.equals("PASSENGER_CHANGES") ? scope == Scope.EVERYONE
                : key.equals("PAYOUT") ? scope == Scope.EVERYONE || scope == Scope.CAR_SHARING
                : !key.equals("CASH_PAYMENT") || scope != Scope.CAR_SHARING;
        if (!possible) {
            throw invalid("RULE_SCOPE_INVALID", "The rule " + key + " cannot be set for this service or company alone.");
        }
    }

    private Map<String, Object> state(Row rule) {
        var state = new java.util.LinkedHashMap<String, Object>();
        state.put("key", rule.key());
        if (rule.ownerId() != null) {
            state.put("ownerId", rule.ownerId().toString());
        }
        state.put("productType", rule.productType());
        state.put("value", value(rule.value()));
        state.put("startsAt", rule.startsAt().toString());
        state.put("endsAt", rule.endsAt() == null ? null : rule.endsAt().toString());
        return state;
    }

    private Map<String, Object> value(String text) {
        return json.readValue(text, new TypeReference<>() {});
    }

    private static Row row(ResultSet row, int number) throws SQLException {
        var end = row.getObject("ends_at", OffsetDateTime.class);
        return new Row(
                row.getObject("id", UUID.class), row.getString("rule_key"), row.getObject("owner_id", UUID.class), row.getString("product_type"), row.getString("value"),
                row.getObject("starts_at", OffsetDateTime.class).toInstant(), end == null ? null : end.toInstant(),
                row.getObject("created_by", UUID.class), row.getString("reason"));
    }

    private static OffsetDateTime utc(Instant moment) {
        return moment == null ? null : moment.atOffset(java.time.ZoneOffset.UTC);
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
