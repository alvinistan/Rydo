package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.security.AccessTokens;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

/** Rules B1 and B3 of docs/SRS/seat-reservation-and-full-van-hire.md. */
@IntegrationTest
@Transactional
class BusinessRulesTest {

    private static final String RULES = "/api/v1/admin/business-rules";
    private static final LocalDate TODAY = LocalDate.now(ZoneId.of("Asia/Colombo"));

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    @Autowired
    AccessTokens tokens;

    private UUID admin;

    @BeforeEach
    void createAdmin() {
        admin = jdbc.sql("INSERT INTO users (full_name, phone) VALUES ('Admin One', '+94770000002') RETURNING id").query(UUID.class).single();
    }

    @Test
    void theStartValuesAreTheOnesFromTheRequirements() {
        assertThat(rule("COMMISSION", null, TODAY.plusDays(1), "percent")).isEqualTo("10");
        assertThat(rule("CANCELLATION", null, TODAY.plusDays(1), "freeUntilHours")).isEqualTo("24");
        assertThat(rule("PAYOUT", null, TODAY.plusDays(1), "weekday")).isEqualTo("5");
        assertThat(rule("CASH_PAYMENT", null, TODAY.plusDays(1), "enabled")).isEqualTo("false");
        assertThat(rule("TRANSFER_DEADLINE", null, TODAY.plusDays(1), "hoursBeforeDeparture")).isEqualTo("3");
        assertThat(rule("TRANSFER_DIFFERENCE", null, TODAY.plusDays(1), "platformPercent")).isEqualTo("100");
    }

    @Test
    void aPlannedChangeStartsOnItsDayAndKeepsTheNameOfTheAdmin() throws Exception {
        change("EVERYONE", 5, "COMMISSION", "{\"percent\": 12.5}").andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.key == 'COMMISSION' && @.status == 'PLANNED')].changedBy").value("Admin One"));
        assertThat(rule("COMMISSION", null, TODAY.plusDays(4), "percent")).isEqualTo("10");
        assertThat(rule("COMMISSION", null, TODAY.plusDays(5), "percent")).isEqualTo("12.5");
        assertThat(jdbc.sql("SELECT (before_state->'value'->>'percent') || ' to ' || (after_state->'value'->>'percent') FROM audit_logs WHERE actor_id = ?")
                .param(admin).query(String.class).list()).containsExactly("10 to 12.5");
    }

    @Test
    void changesFitBetweenEachOtherInAnyOrder() throws Exception {
        change("EVERYONE", 10, "COMMISSION", "{\"percent\": 15}").andExpect(status().isOk());
        change("EVERYONE", 5, "COMMISSION", "{\"percent\": 12}").andExpect(status().isOk());
        change("EVERYONE", 5, "COMMISSION", "{\"percent\": 13}").andExpect(status().isOk());
        assertThat(List.of(percentOn(4), percentOn(5), percentOn(9), percentOn(10))).containsExactly("10", "13", "13", "15");

        var id = jdbc.sql("SELECT id FROM business_rules WHERE value->>'percent' = '13'").query(UUID.class).single();
        send(delete(RULES + "/" + id), null).andExpect(status().isNoContent());
        assertThat(List.of(percentOn(5), percentOn(9), percentOn(10))).containsExactly("10", "10", "15");
    }

    @Test
    void aChangeForTodayAppliesFromNow() throws Exception {
        change("EVERYONE", 0, "CASH_PAYMENT", "{\"enabled\": true}").andExpect(status().isOk());
        assertThat(rule("CASH_PAYMENT", null, TODAY.plusDays(1), "enabled")).isEqualTo("true");
        assertThat(jdbc.sql("SELECT count(*) FROM business_rules WHERE rule_key = 'CASH_PAYMENT'").query(Integer.class).single()).isEqualTo(2);
    }

    @Test
    void aRuleForOneServiceWinsThereOnly() throws Exception {
        change("SEAT_RESERVATION", 2, "COMMISSION", "{\"percent\": 8}").andExpect(status().isOk());
        assertThat(rule("COMMISSION", "RETURN_TRIP", TODAY.plusDays(2), "percent")).isEqualTo("8");
        assertThat(rule("COMMISSION", "SCHEDULED", TODAY.plusDays(2), "percent")).isEqualTo("8");
        assertThat(rule("COMMISSION", "PRIVATE_HIRE", TODAY.plusDays(2), "percent")).isEqualTo("10");
        change("SEAT_RESERVATION", 2, "PAYOUT", "{\"frequency\": \"DAILY\", \"minimumAmount\": 0, \"hoursAfterTrip\": 0, \"automatic\": true}")
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_SCOPE_INVALID"));
    }

    @Test
    void nothingStartsInThePastAndHistoryStays() throws Exception {
        change("EVERYONE", -1, "COMMISSION", "{\"percent\": 5}")
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_IN_THE_PAST"));
        var running = jdbc.sql("SELECT id FROM business_rules WHERE rule_key = 'COMMISSION'").query(UUID.class).single();
        send(delete(RULES + "/" + running), null).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_NEEDED"));
        assertThatThrownBy(() -> jdbc.sql("UPDATE business_rules SET value = '{\"percent\": 1}' WHERE id = ?").param(running).update())
                .hasMessageContaining("only the end of a current rule can change");
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "{\"percent\": 101}", "{\"percent\": -1}", "{\"percent\": \"ten\"}", "{\"percent\": null}", "{}", "{\"percent\": 10, \"extra\": 1}"
    })
    void wrongValuesAreRefused(String value) throws Exception {
        change("EVERYONE", 1, "COMMISSION", value).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_VALUE_INVALID"));
    }

    @Test
    void onlyAdminsSeeAndChangeRules() throws Exception {
        mvc.perform(get(RULES)).andExpect(status().isUnauthorized());
        mvc.perform(get(RULES).header("Authorization", "Bearer " + tokens.issue(admin, List.of("OWNER", "SUPPORT"))))
                .andExpect(status().isForbidden());
    }

    private String percentOn(int days) {
        return rule("COMMISSION", null, TODAY.plusDays(days), "percent");
    }

    private String rule(String key, String product, LocalDate day, String field) {
        return jdbc.sql("SELECT (business_rule(:key, NULL, :product, :moment)).value->>:field")
                .param("key", key).param("product", product, java.sql.Types.VARCHAR)
                .param("moment", day.atStartOfDay(ZoneId.of("Asia/Colombo")).toOffsetDateTime()).param("field", field)
                .query(String.class).single();
    }

    private ResultActions change(String scope, int days, String key, String value) throws Exception {
        return send(post(RULES), """
                {"scope": "%s", "startsOn": "%s", "changes": [{"key": "%s", "value": %s}]}""".formatted(scope, TODAY.plusDays(days), key, value));
    }

    private ResultActions send(MockHttpServletRequestBuilder request, String body) throws Exception {
        request.header("Authorization", "Bearer " + tokens.issue(admin, List.of("ADMIN")));
        return mvc.perform(body == null ? request : request.contentType(MediaType.APPLICATION_JSON).content(body));
    }
}
