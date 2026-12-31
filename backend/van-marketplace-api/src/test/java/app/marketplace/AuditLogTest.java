package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** The page that shows who changed what. */
class AuditLogTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);
    private static final LocalDate TODAY = LocalDate.now(ZoneId.of("Asia/Colombo"));

    @Test
    void aDecisionIsFoundByNameWithItsReason() throws Exception {
        var id = approvedCompany(owner);
        var name = jdbc.sql("UPDATE owners SET display_name = 'Audit 100% ' || left(id::text, 8) WHERE id = ?::uuid RETURNING display_name").param(id).query(String.class).single();
        decide("owners", id, "{\"decision\": \"SUSPEND\", \"message\": \"False papers\"}").andExpect(status().isOk());
        list("text", name).andExpect(jsonPath("$.entries[0].action").value("SUSPEND")).andExpect(jsonPath("$.entries[0].type").value("OWNER"))
                .andExpect(jsonPath("$.entries[0].name").value(name)).andExpect(jsonPath("$.entries[0].reason").value("False papers"))
                .andExpect(jsonPath("$.entries[0].actorRole").value("ADMIN")).andExpect(jsonPath("$.entries[0].before.status").value("VERIFIED"))
                .andExpect(jsonPath("$.entries[0].after.status").value("SUSPENDED"));
        list("text", name, "group", "MONEY").andExpect(jsonPath("$.entries").isEmpty());
        list("text", name, "to", TODAY.minusDays(1).toString()).andExpect(jsonPath("$.entries").isEmpty());
        list("text", name, "from", TODAY.toString(), "to", TODAY.toString()).andExpect(jsonPath("$.entries[0].action").value("SUSPEND"));
        // A percent sign is a sign, not a wildcard.
        list("text", "Audit%" + name.substring(11)).andExpect(jsonPath("$.entries").isEmpty());
        // The phone number finds what the person did, however it is written.
        list("text", "0" + owner.phone().substring(3)).andExpect(jsonPath("$.entries[?(@.action == 'REGISTER')]").isNotEmpty());
    }

    @Test
    void changesOfStateAreThereOnceWithTheirReason() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var priya = person("PASSENGER");
        var booking = paid(priya, trip, false, 3);
        var reference = jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
        list("text", reference).andExpect(jsonPath("$.entries.length()").value(2)).andExpect(jsonPath("$.entries[0].action").value("STATUS"))
                .andExpect(jsonPath("$.entries[0].before.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.entries[0].after.status").value("CONFIRMED"));
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"Engine\", \"refundPassengers\": true}")).andExpect(status().isOk());
        var code = jdbc.sql("SELECT reference FROM trips WHERE id = ?::uuid").param(trip).query(String.class).single();
        List<String> actions = JsonPath.read(list("text", code).andReturn().getResponse().getContentAsString(), "$.entries[*].action");
        assertThat(actions).startsWith("CANCEL").contains("PUBLISH", "CREATE").doesNotContain("STATUS");
        list("text", code).andExpect(jsonPath("$.entries[0].reason").value("Engine"));
    }

    @Test
    void olderEntriesFollowWithoutGapsOrDoubles() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        paid(person("PASSENGER"), trip, false, 3);
        var actor = jdbc.sql("SELECT id FROM users WHERE phone = ?").param(owner.phone()).query(java.util.UUID.class).single();
        // Many entries of one moment
        jdbc.sql("INSERT INTO audit_logs (actor_id, action, entity_type) SELECT ?, 'UPDATE', 'USER' FROM generate_series(1, 120)").param(actor).update();
        var expected = jdbc.sql("SELECT (SELECT count(*) FROM audit_logs WHERE actor_id = :a) + (SELECT count(*) FROM status_history s WHERE actor_id = :a AND NOT EXISTS (SELECT 1 FROM audit_logs l WHERE l.entity_id = s.entity_id AND l.entity_type = s.entity_type AND l.created_at = s.created_at))")
                .param("a", actor).query(Integer.class).single();
        var seen = new ArrayList<String>();
        String next = null;
        do {
            var body = (next == null ? list("text", owner.phone()) : list("text", owner.phone(), "before", next)).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
            seen.addAll(JsonPath.read(body, "$.entries[*].id"));
            next = JsonPath.<List<String>>read(body, "$[?(@.next)].next").stream().findFirst().orElse(null);
        } while (next != null);
        assertThat(seen).doesNotHaveDuplicates().hasSizeGreaterThanOrEqualTo(expected);
        list("before", "nonsense").andExpect(status().isBadRequest());
    }

    @Test
    void onlyAdminsReadItAndADownloadIsWrittenDown() throws Exception {
        for (var other : List.of(owner, person("PASSENGER"))) {
            as(other, get("/api/v1/admin/audit-log")).andExpect(status().isForbidden());
            as(other, get("/api/v1/admin/audit-log/file")).andExpect(status().isForbidden());
        }
        var id = approvedCompany(owner);
        jdbc.sql("UPDATE owners SET display_name = '=1+1, ' || left(id::text, 8) WHERE id = ?::uuid").param(id).update();
        var file = new String(as(admin, get("/api/v1/admin/audit-log/file").param("text", "=1+1, " + id.substring(0, 8))).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray(), StandardCharsets.UTF_8);
        assertThat(file).startsWith("\uFEFFTime in Sri Lanka,").contains("\"'=1+1, " + id.substring(0, 8) + "\"").contains(",APPROVE,");
        list("group", "PEOPLE").andExpect(jsonPath("$.entries[?(@.action == 'DOWNLOAD')]").isNotEmpty());
    }

    private ResultActions list(String... filter) throws Exception {
        var request = get("/api/v1/admin/audit-log");
        for (int i = 0; i < filter.length; i += 2) {
            request.param(filter[i], filter[i + 1]);
        }
        return as(admin, request);
    }
}
