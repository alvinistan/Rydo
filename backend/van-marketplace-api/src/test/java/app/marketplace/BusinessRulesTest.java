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
import org.junit.jupiter.params.provider.CsvSource;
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

    /** Other tests give companies rules that an admin could not save. They must not count here. Undone after each test. */
    @BeforeEach
    void withoutRulesOfOtherCompanies() {
        jdbc.sql("UPDATE business_rules SET effective = tstzrange(lower(effective), now()) WHERE owner_id IS NOT NULL AND upper_inf(effective)").update();
    }

    @BeforeEach
    void createAdmin() {
        admin = jdbc.sql("INSERT INTO users (full_name, phone) VALUES ('Admin One', '+94770000002') RETURNING id").query(UUID.class).single();
    }

    @Test
    void theStartValuesAreTheOnesFromTheRequirements() {
        assertThat(rule("COMMISSION", null, TODAY.plusDays(1), "percent")).isEqualTo("10");
        assertThat(rule("CANCELLATION", null, TODAY.plusDays(1), "steps")).contains("72", "100", "48", "80", "12", "70", "50");
        assertThat(rule("PAYOUT", null, TODAY.plusDays(1), "weekday")).isEqualTo("5");
        assertThat(rule("CASH_PAYMENT", null, TODAY.plusDays(1), "enabled")).isEqualTo("false");
        assertThat(rule("TRANSFER_DEADLINE", null, TODAY.plusDays(1), "hoursBeforeDeparture")).isEqualTo("6");
        assertThat(rule("TRANSFER_REFUSAL", null, TODAY.plusDays(1), "answerUntilHours")).isEqualTo("3");
        assertThat(rule("TRANSFER_REFUSAL", null, TODAY.plusDays(1), "withoutAnswer")).isEqualTo("ACCEPT");
        assertThat(rule("EXTRA_CHARGES", null, TODAY.plusDays(1), "enabled")).isEqualTo("false");
        assertThat(rule("PASSENGER_CHANGES", null, TODAY.plusDays(1), "moveUntilHours")).isEqualTo("3");
        assertThat(rule("PASSENGER_CHANGES", null, TODAY.plusDays(1), "holdUntilHours")).isEqualTo("3");
        assertThat(rule("PASSENGER_CHANGES", null, TODAY.plusDays(1), "tokenMonths")).isEqualTo("6");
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
    void theRefundGetsSmallerTowardsTheDeparture() throws Exception {
        for (var wrong : List.of("[]", "[{\"hoursBefore\": 24, \"percent\": 100}]", "[{\"hoursBefore\": 24, \"percent\": 50}, {\"hoursBefore\": 0, \"percent\": 60}]",
                "[{\"hoursBefore\": 24, \"percent\": 100}, {\"hoursBefore\": 24, \"percent\": 50}, {\"hoursBefore\": 0, \"percent\": 0}]",
                "[{\"hoursBefore\": 0, \"percent\": 101}]", "[{\"hoursBefore\": 0}]", "{\"hoursBefore\": 0, \"percent\": 10}", "[{\"hoursBefore\": 1.5, \"percent\": 100}, {\"hoursBefore\": 0, \"percent\": 10}]")) {
            assertThat(jdbc.sql("SELECT COALESCE(valid_refund_steps(?::jsonb), false)").param("{\"steps\": " + wrong + "}").query(Boolean.class).single()).as(wrong).isFalse();
        }
        change("CAR_SHARING", 3, "CANCELLATION", "{\"steps\": [{\"hoursBefore\": 24, \"percent\": 90}, {\"hoursBefore\": 0, \"percent\": 0}]}").andExpect(status().isOk());
        change("EVERYONE", 3, "CANCELLATION", "{\"steps\": []}").andExpect(jsonPath("$.code").value("RULE_VALUE_INVALID"));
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
        assertThat(jdbc.sql("SELECT count(*) FROM business_rules WHERE rule_key = 'CASH_PAYMENT' AND owner_id IS NULL").query(Integer.class).single()).isEqualTo(2);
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
    void whoIsMovedAlwaysHasTimeToAnswer() throws Exception {
        change("SEAT_RESERVATION", 1, "TRANSFER_DEADLINE", "{\"hoursBeforeDeparture\": 4}").andExpect(status().isOk());
        change("EVERYONE", 1, "TRANSFER_DEADLINE", "{\"hoursBeforeDeparture\": 3}")
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_NO_TIME_TO_ANSWER"));
    }

    @Test
    void aRuleForOneCompanyWinsThereOnlyAndCanEnd() throws Exception {
        var nila = company();
        change("SEAT_RESERVATION", 0, "COMMISSION", "{\"percent\": 12}").andExpect(status().isOk());
        change(nila, "EVERYONE", 0, "COMMISSION", "{\"percent\": 7}").andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.ownerId == '" + nila + "')].ownerName").value("Nila Travels"));
        assertThat(commission(nila)).isEqualTo("7");
        assertThat(commission(company())).isEqualTo("12");

        // A new general rule leaves the company alone
        change("SEAT_RESERVATION", 0, "COMMISSION", "{\"percent\": 14}").andExpect(status().isOk());
        assertThat(commission(nila)).isEqualTo("7");
        var id = jdbc.sql("SELECT id FROM business_rules WHERE owner_id = ?").param(nila).query(UUID.class).single();
        send(delete(RULES + "/" + id), null).andExpect(status().isNoContent());
        assertThat(commission(nila)).isEqualTo("14");

        change(UUID.randomUUID(), "EVERYONE", 0, "COMMISSION", "{\"percent\": 7}").andExpect(status().isNotFound());
        change(nila, "EVERYONE", 0, "EXTRA_CHARGES", "{\"enabled\": true, \"limits\": {\"TOLL\": 100}}").andExpect(jsonPath("$.code").value("RULE_SCOPE_INVALID"));
    }

    @Test
    void theOwnRulesOfACompanyLeaveTimeToAnswerToo() throws Exception {
        var nila = company();
        change(nila, "EVERYONE", 1, "TRANSFER_DEADLINE", "{\"hoursBeforeDeparture\": 2}").andExpect(jsonPath("$.code").value("RULE_NO_TIME_TO_ANSWER"));
        change(nila, "EVERYONE", 1, "TRANSFER_DEADLINE", "{\"hoursBeforeDeparture\": 4}").andExpect(status().isOk());
        // Fits the general 6 hours, but not the 4 hours of this company
        change("EVERYONE", 1, "TRANSFER_REFUSAL", "{\"allowed\": true, \"refundPercent\": 100, \"offerOtherTrip\": true, \"answerUntilHours\": 5, \"withoutAnswer\": \"ACCEPT\"}")
                .andExpect(jsonPath("$.code").value("RULE_NO_TIME_TO_ANSWER"));
    }

    private UUID company() {
        return jdbc.sql("WITH u AS (INSERT INTO users (phone) VALUES (:phone) RETURNING id) INSERT INTO owners (user_id, owner_type, display_name, legal_name, contact_phone) SELECT id, 'INDIVIDUAL', 'Nila Travels', 'Nila', :phone FROM u RETURNING id")
                .param("phone", CompanySteps.newPhone()).query(UUID.class).single();
    }

    private String commission(UUID company) {
        return jdbc.sql("SELECT (business_rule('COMMISSION', ?, 'RETURN_TRIP', clock_timestamp())).value->>'percent'").param(company).query(String.class).single();
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "{\"enabled\": true, \"limits\": {}}", "{\"enabled\": true, \"limits\": {\"GIFT\": 100}}", "{\"enabled\": true, \"limits\": {\"TOLL\": 0}}",
        "{\"enabled\": true, \"limits\": {\"TOLL\": \"many\"}}", "{\"enabled\": true, \"limits\": 5}", "{\"enabled\": true}"
    })
    void extraChargesNeedAKindWithALimit(String value) throws Exception {
        change("EVERYONE", 1, "EXTRA_CHARGES", value).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_VALUE_INVALID"));
    }

    @Test
    void extraChargesAreSwitchedOnForEverybody() throws Exception {
        change("SEAT_RESERVATION", 1, "EXTRA_CHARGES", "{\"enabled\": false, \"limits\": {}}").andExpect(jsonPath("$.code").value("RULE_SCOPE_INVALID"));
        change("EVERYONE", 1, "EXTRA_CHARGES", "{\"enabled\": true, \"limits\": {\"TOLL\": 2500.5}}").andExpect(status().isOk());
    }

    @Test
    void carSharingHasItsOwnRulesAndLeavesTheVansAlone() throws Exception {
        assertThat(rule("CS_SEAT_PRICE", "CAR_SHARING", TODAY.plusDays(1), "maximum")).as("owners decide").isNull();
        assertThat(rule("CS_PASSENGER_FEE", "CAR_SHARING", TODAY.plusDays(1), "amount")).isEqualTo("0");
        change("CAR_SHARING", 1, "COMMISSION", "{\"percent\": 12}").andExpect(status().isOk());
        assertThat(rule("COMMISSION", "CAR_SHARING", TODAY.plusDays(1), "percent")).isEqualTo("12");
        assertThat(rule("COMMISSION", "RETURN_TRIP", TODAY.plusDays(1), "percent")).isEqualTo("10");
        change("CAR_SHARING", 1, "PAYOUT", "{\"frequency\": \"DAILY\", \"minimumAmount\": 0, \"hoursAfterTrip\": 0, \"automatic\": true}")
                .andExpect(status().isOk());
        assertThat(rule("PAYOUT", "PRIVATE_HIRE", TODAY.plusDays(1), "frequency")).isEqualTo("WEEKLY");
        for (var limits : List.of("{\"maximum\": 9000}", "{\"minimum\": 500}", "{\"minimum\": 500, \"maximum\": 9000}", "{}")) {
            change("CAR_SHARING", 1, "CS_SEAT_PRICE", limits).andExpect(status().isOk());
        }

        var running = jdbc.sql("SELECT id FROM business_rules WHERE rule_key = 'CS_SEAT_HOLD'").query(UUID.class).single();
        send(delete(RULES + "/" + running), null).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_NEEDED"));
    }

    @ParameterizedTest
    @CsvSource({"EVERYONE,CS_SEAT_HOLD,minutes", "SEAT_RESERVATION,CS_DETOUR,maxKm", "CAR_SHARING,TRANSFER_DEADLINE,hoursBeforeDeparture"})
    void rulesStayWithTheirOwnService(String scope, String key, String field) throws Exception {
        change(scope, 1, key, "{\"%s\": 5}".formatted(field))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_SCOPE_INVALID"));
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "CS_SEAT_PRICE|{\"minimum\": 900, \"maximum\": 800}", "CS_SEAT_PRICE|{\"minimum\": 0}", "CS_PASSENGER_FEE|{\"amount\": -1}",
        "CS_SEAT_HOLD|{\"minutes\": 0}", "CS_DETOUR|{\"maxKm\": -1}"
    })
    void wrongCarSharingValuesAreRefused(String key, String value) throws Exception {
        change("CAR_SHARING", 1, key, value).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("RULE_VALUE_INVALID"));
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
                .query((row, n) -> java.util.Optional.ofNullable(row.getString(1))).single().orElse(null);
    }

    private ResultActions change(String scope, int days, String key, String value) throws Exception {
        return change(null, scope, days, key, value);
    }

    private ResultActions change(UUID company, String scope, int days, String key, String value) throws Exception {
        return send(post(RULES), """
                {%s"scope": "%s", "startsOn": "%s", "changes": [{"key": "%s", "value": %s}]}""".formatted(company == null ? "" : "\"ownerId\": \"" + company + "\", ", scope, TODAY.plusDays(days), key, value));
    }

    private ResultActions send(MockHttpServletRequestBuilder request, String body) throws Exception {
        request.header("Authorization", "Bearer " + tokens.issue(admin, List.of("ADMIN")));
        return mvc.perform(body == null ? request : request.contentType(MediaType.APPLICATION_JSON).content(body));
    }
}
