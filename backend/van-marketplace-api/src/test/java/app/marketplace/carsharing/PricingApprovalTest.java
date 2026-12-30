package app.marketplace.carsharing;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.equalTo;
import static org.hamcrest.Matchers.hasItems;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.IntegrationTest;
import jakarta.persistence.EntityManager;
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
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.transaction.annotation.Transactional;

@IntegrationTest
@Transactional
class PricingApprovalTest {

    private static final String ADMIN = "/api/v1/admin/car-sharing/approvals";
    private static final String END = """
            {"reason": "The insurer withdrew it"}""";

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    @Autowired
    EntityManager entities;

    private final LocalDate today = LocalDate.now(ZoneId.of("Asia/Colombo"));
    private UUID admin;

    @BeforeEach
    void createAdmin() {
        admin = jdbc.sql("INSERT INTO users (phone) VALUES ('+94770000002') RETURNING id").query(UUID.class).single();
    }

    @Test
    void carSharingStartsClosed() throws Exception {
        assertThat(jdbc.sql("SELECT count(*) FROM cs_pricing_approvals").query(Integer.class).single()).isZero();
        expectOpen();
    }

    @ParameterizedTest
    @CsvSource({"COST_SHARING,LEGAL,INSURANCE", "FIXED_PRICE,INSURANCE,LEGAL"})
    void bothApprovalsAreNeededAndOpenOnlyTheirOwnMethod(String method, String first, String second) throws Exception {
        add(method, first, today, today.plusYears(1)).andExpect(status().isCreated()).andExpect(jsonPath("$.state").value("VALID"));
        expectOpen();
        add(method, second, today, today.plusYears(1)).andExpect(status().isCreated());
        expectOpen(method);
    }

    @Test
    void theOtherMethodsApprovalDoesNotCount() throws Exception {
        add("COST_SHARING", "LEGAL", today, today).andExpect(status().isCreated());
        add("FIXED_PRICE", "INSURANCE", today, today).andExpect(status().isCreated());
        expectOpen();
    }

    @Test
    void bothMustBeValidOnTheSameDay() throws Exception {
        add("COST_SHARING", "LEGAL", today, today).andExpect(status().isCreated());
        add("COST_SHARING", "INSURANCE", today.plusDays(1), today.plusDays(9))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.state").value("PLANNED"));
        expectOpen();

        jdbc.sql("""
                INSERT INTO cs_pricing_approvals (pricing_method, kind, approved_by, document, valid_from, valid_until, recorded_by)
                VALUES ('COST_SHARING', 'INSURANCE', 'Test only', 'Not a real document', ?, ?, ?)
                """).params(today.minusDays(9), today.minusDays(1), admin).update();
        expectOpen();
        request(get(ADMIN), null).andExpect(jsonPath("$.approvals[*].state", hasItems("VALID", "PLANNED", "EXPIRED")));
    }

    @Test
    void endingAnApprovalClosesTheMethodAndKeepsTheHistory() throws Exception {
        add("COST_SHARING", "LEGAL", today, today.plusDays(9));
        add("COST_SHARING", "INSURANCE", today, today.plusDays(9));
        var id = jdbc.sql("SELECT id FROM cs_pricing_approvals WHERE kind = 'INSURANCE'").query(UUID.class).single();

        request(post(ADMIN + "/" + id + "/end"), "{\"reason\": \" \"}").andExpect(status().isBadRequest());
        request(post(ADMIN + "/" + id + "/end"), END).andExpect(status().isOk()).andExpect(jsonPath("$.state").value("ENDED"));
        expectOpen();
        request(post(ADMIN + "/" + id + "/end"), END)
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("APPROVAL_ALREADY_ENDED"));
        request(get(ADMIN), null).andExpect(jsonPath("$.approvals.length()").value(2));

        // A new one may cover the same days again.
        add("COST_SHARING", "INSURANCE", today, today.plusDays(9)).andExpect(status().isCreated());
        expectOpen("COST_SHARING");

        assertThat(jdbc.sql("""
                SELECT action || ' ' || (after_state->>'state') FROM audit_logs WHERE entity_id = ? AND actor_id = ? ORDER BY id
                """).params(id, admin).query(String.class).list()).containsExactly("CREATE VALID", "END ENDED");
    }

    @Test
    void overlappingApprovalsAreRefused() throws Exception {
        add("FIXED_PRICE", "LEGAL", today, today.plusDays(9)).andExpect(status().isCreated());
        add("FIXED_PRICE", "LEGAL", today.plusDays(9), today.plusDays(20))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("APPROVAL_OVERLAPS"));
    }

    @Test
    void anApprovalFollowsOnFromThePreviousOne() throws Exception {
        add("FIXED_PRICE", "LEGAL", today, today.plusDays(9)).andExpect(status().isCreated());
        add("FIXED_PRICE", "LEGAL", today.plusDays(10), today.plusDays(20)).andExpect(status().isCreated());
    }

    @Test
    void wrongInputIsRefused() throws Exception {
        add("FIXED_PRICE", "LEGAL", today.plusDays(2), today.plusDays(1))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("APPROVAL_DATES_INVALID"));
        add("FIXED_PRICE", "LEGAL", today.minusDays(9), today.minusDays(1)).andExpect(status().is(422));
        request(post(ADMIN), "{}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors[*].field", hasItems("pricingMethod", "kind", "approvedBy", "document", "validFrom", "validUntil")));
        request(post(ADMIN + "/" + UUID.randomUUID() + "/end"), END).andExpect(status().isNotFound());
    }

    @ParameterizedTest
    @ValueSource(strings = {"UPDATE cs_pricing_approvals SET valid_until = valid_until + 1", "DELETE FROM cs_pricing_approvals"})
    void theDatabaseKeepsApprovalsAsRecorded(String change) throws Exception {
        add("FIXED_PRICE", "LEGAL", today, today).andExpect(status().isCreated());
        entities.flush();
        assertThatThrownBy(() -> jdbc.sql(change).update()).hasMessageContaining("only be ended");
    }

    @Test
    void onlyAdminsSeeAndRecordApprovals() throws Exception {
        mvc.perform(get(ADMIN)).andExpect(status().isUnauthorized());
        for (var role : new String[] {"PASSENGER", "OWNER", "DRIVER"}) {
            for (var request : new MockHttpServletRequestBuilder[] {get(ADMIN), post(ADMIN), post(ADMIN + "/" + admin + "/end")}) {
                mvc.perform(request.contentType(MediaType.APPLICATION_JSON).content(END).with(as(role))).andExpect(status().isForbidden());
            }
        }
    }

    private ResultActions add(String method, String kind, LocalDate from, LocalDate until) throws Exception {
        return request(post(ADMIN), """
                {"pricingMethod": "%s", "kind": "%s", "approvedBy": "Test only", "document": "Not a real document",
                 "validFrom": "%s", "validUntil": "%s"}""".formatted(method, kind, from, until));
    }

    /** What everyone sees must match what the database lets trips do. */
    private void expectOpen(String... methods) throws Exception {
        entities.flush();
        entities.clear();
        mvc.perform(get("/api/v1/car-sharing/status"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.open").value(methods.length > 0))
                .andExpect(jsonPath("$.pricingMethods", equalTo(List.of(methods))));
        assertThat(jdbc.sql("SELECT m FROM unnest(ARRAY['COST_SHARING','FIXED_PRICE']) m WHERE cs_pricing_open(m, now())")
                .query(String.class).list()).containsExactly(methods);
    }

    private ResultActions request(MockHttpServletRequestBuilder request, String body) throws Exception {
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(body);
        }
        entities.flush();
        entities.clear();
        return mvc.perform(request.with(as("ADMIN")));
    }

    private RequestPostProcessor as(String role) {
        return jwt().jwt(token -> token.subject(admin.toString())).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
