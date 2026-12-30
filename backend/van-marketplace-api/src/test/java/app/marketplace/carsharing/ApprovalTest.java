package app.marketplace.carsharing;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasItems;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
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
import org.springframework.test.json.JsonCompareMode;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.transaction.annotation.Transactional;

@IntegrationTest
@Transactional
class ApprovalTest {

    private static final String ADMIN = "/api/v1/admin/car-sharing";
    private static final String APPROVALS = ADMIN + "/approvals";
    private static final String OPENING = ADMIN + "/opening";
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
        admin = jdbc.sql("INSERT INTO users (phone) VALUES ('+94770000003') RETURNING id").query(UUID.class).single();
    }

    @Test
    void carSharingStartsClosed() throws Exception {
        expectOpen(false);
        setOpen(true).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("APPROVALS_MISSING"));
    }

    @ParameterizedTest
    @CsvSource({"LEGAL,INSURANCE", "INSURANCE,LEGAL"})
    void anAdminOpensItAndOnlyWithBothApprovals(String first, String second) throws Exception {
        add(first, today, today.plusYears(1)).andExpect(status().isCreated()).andExpect(jsonPath("$.state").value("VALID"));
        setOpen(true).andExpect(status().isConflict());
        add(second, today, today.plusYears(1)).andExpect(status().isCreated());
        expectOpen(false);
        setOpen(true).andExpect(status().isOk()).andExpect(jsonPath("$.open").value(true));
        expectOpen(true);
        setOpen(true).andExpect(status().isOk());
        setOpen(false).andExpect(status().isOk());
        expectOpen(false);
        assertThat(log("CAR_SHARING")).containsExactly("OPEN", "CLOSE");
    }

    @Test
    void bothMustBeValidOnTheSameDay() throws Exception {
        add("LEGAL", today, today).andExpect(status().isCreated());
        add("INSURANCE", today.plusDays(1), today.plusDays(9))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.state").value("PLANNED"));
        expired("INSURANCE");
        setOpen(true).andExpect(status().isConflict());
        request(get(OPENING), null).andExpect(jsonPath("$.approved").value(false))
                .andExpect(jsonPath("$.approvals[*].state", hasItems("VALID", "PLANNED", "EXPIRED")));
    }

    @Test
    void endingAnApprovalClosesItAndKeepsTheHistory() throws Exception {
        // Other tests may have left ended approvals behind. They are kept forever.
        var before = jdbc.sql("SELECT count(*) FROM cs_approvals").query(Integer.class).single();
        add("LEGAL", today, today.plusDays(9));
        add("INSURANCE", today, today.plusDays(9));
        setOpen(true).andExpect(status().isOk());
        var id = jdbc.sql("SELECT id FROM cs_approvals WHERE kind = 'INSURANCE' AND recorded_by = ?").param(admin).query(UUID.class).single();

        request(post(APPROVALS + "/" + id + "/end"), "{\"reason\": \" \"}").andExpect(status().isBadRequest());
        request(post(APPROVALS + "/" + id + "/end"), END).andExpect(status().isOk()).andExpect(jsonPath("$.state").value("ENDED"));
        expectOpen(false);
        request(post(APPROVALS + "/" + id + "/end"), END)
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("APPROVAL_ALREADY_ENDED"));

        // A new approval may cover the same days, but an admin has to open Car Sharing again.
        add("INSURANCE", today, today.plusDays(9)).andExpect(status().isCreated());
        expectOpen(false);
        setOpen(true).andExpect(status().isOk());
        expectOpen(true);
        request(get(OPENING), null).andExpect(jsonPath("$.approvals.length()").value(before + 3));
        assertThat(log("CS_APPROVAL")).containsExactly("CREATE", "CREATE", "END", "CREATE");
        assertThat(log("CAR_SHARING")).containsExactly("OPEN", "CLOSE", "OPEN");
    }

    @Test
    void afterAnApprovalRanOutANewOneDoesNotOpenItByItself() throws Exception {
        add("LEGAL", today, today.plusDays(9));
        expired("INSURANCE");
        // As if it had been opened while the insurance approval was still valid.
        jdbc.sql("ALTER TABLE cs_openings DISABLE TRIGGER needs_approval").update();
        jdbc.sql("INSERT INTO cs_openings (open, changed_by) VALUES (true, ?)").param(admin).update();
        jdbc.sql("ALTER TABLE cs_openings ENABLE TRIGGER needs_approval").update();
        expectOpen(false);
        add("INSURANCE", today, today.plusDays(9)).andExpect(status().isCreated());
        expectOpen(false);
    }

    @Test
    void anApprovalFollowsOnFromThePreviousOneWithoutOverlap() throws Exception {
        add("LEGAL", today, today.plusDays(9)).andExpect(status().isCreated());
        add("LEGAL", today.plusDays(10), today.plusDays(20)).andExpect(status().isCreated());
        add("LEGAL", today.plusDays(20), today.plusDays(30))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("APPROVAL_OVERLAPS"));
    }

    @Test
    void wrongInputIsRefused() throws Exception {
        add("LEGAL", today.plusDays(2), today.plusDays(1))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("APPROVAL_DATES_INVALID"));
        add("LEGAL", today.minusDays(9), today.minusDays(1)).andExpect(status().is(422));
        request(post(APPROVALS), "{}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors[*].field", hasItems("kind", "approvedBy", "document", "validFrom", "validUntil")));
        request(post(APPROVALS + "/" + UUID.randomUUID() + "/end"), END).andExpect(status().isNotFound());
    }

    @ParameterizedTest
    @ValueSource(strings = {"UPDATE cs_approvals SET valid_until = valid_until + 1", "DELETE FROM cs_approvals"})
    void theDatabaseKeepsApprovalsAsRecorded(String change) throws Exception {
        add("LEGAL", today, today).andExpect(status().isCreated());
        entities.flush();
        assertThatThrownBy(() -> jdbc.sql(change).update()).hasMessageContaining("only be ended");
    }

    @Test
    void onlyAdminsSeeAndRecordApprovals() throws Exception {
        mvc.perform(get(OPENING)).andExpect(status().isUnauthorized());
        for (var role : new String[] {"PASSENGER", "OWNER", "DRIVER"}) {
            for (var request : new MockHttpServletRequestBuilder[] {get(OPENING), put(OPENING), post(APPROVALS), post(APPROVALS + "/" + admin + "/end")}) {
                mvc.perform(request.contentType(MediaType.APPLICATION_JSON).content(END).with(as(role))).andExpect(status().isForbidden());
            }
        }
    }

    private ResultActions add(String kind, LocalDate from, LocalDate until) throws Exception {
        return request(post(APPROVALS), """
                {"kind": "%s", "approvedBy": "Test only", "document": "Not a real document",
                 "validFrom": "%s", "validUntil": "%s"}""".formatted(kind, from, until));
    }

    private void expired(String kind) {
        jdbc.sql("""
                INSERT INTO cs_approvals (kind, approved_by, document, valid_from, valid_until, recorded_by)
                VALUES (?, 'Test only', 'Not a real document', ?, ?, ?)
                """).params(kind, today.minusDays(9), today.minusDays(1), admin).update();
    }

    private ResultActions setOpen(boolean open) throws Exception {
        return request(put(OPENING), "{\"open\": %s}".formatted(open));
    }

    private List<String> log(String type) {
        return jdbc.sql("SELECT action FROM audit_logs WHERE entity_type = ? AND actor_id = ? ORDER BY id")
                .params(type, admin).query(String.class).list();
    }

    /** What everyone sees must match what the database lets trips do. */
    private void expectOpen(boolean open) throws Exception {
        entities.flush();
        entities.clear();
        mvc.perform(get("/api/v1/car-sharing/status"))
                .andExpect(status().isOk())
                .andExpect(content().json("{\"open\": %s}".formatted(open), JsonCompareMode.STRICT));
        assertThat(jdbc.sql("SELECT cs_open(now())").query(Boolean.class).single()).isEqualTo(open);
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
