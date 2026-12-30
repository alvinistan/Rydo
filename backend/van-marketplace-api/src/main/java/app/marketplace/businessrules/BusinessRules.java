package app.marketplace.businessrules;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/** The rules in force now. A rule for one company wins over one for a product, and that over one for everybody. */
@Service
@Transactional(readOnly = true)
public class BusinessRules {

    /** Bookings keep the id, so that a later rule does not change them. */
    public record Rule(UUID id, Map<String, Object> value) {}

    private final JdbcClient jdbc;
    private final JsonMapper json;

    BusinessRules(JdbcClient jdbc, JsonMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    public Rule current(String key, UUID ownerId, String productType) {
        return find(key, ownerId, productType).orElseThrow(() -> new IllegalStateException("The business rule " + key + " is not set"));
    }

    public Optional<Rule> find(String key, UUID ownerId, String productType) {
        return jdbc.sql("SELECT r.id, r.value::text AS value FROM business_rule(:key, :owner, :product, now()) r WHERE r.id IS NOT NULL")
                .param("key", key).param("owner", ownerId).param("product", productType)
                .query(this::rule).optional();
    }

    /** A rule that something was agreed under, also when it is no longer in force. */
    public Rule byId(UUID id) {
        return jdbc.sql("SELECT id, value::text AS value FROM business_rules WHERE id = ?").param(id).query(this::rule).single();
    }

    private Rule rule(ResultSet row, int number) throws SQLException {
        return new Rule(row.getObject("id", UUID.class), json.readValue(row.getString("value"), new TypeReference<Map<String, Object>>() {}));
    }
}
