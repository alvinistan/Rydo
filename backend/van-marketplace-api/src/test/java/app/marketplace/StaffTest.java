package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Admins add colleagues, help them back in, and end their access. */
@IntegrationTest
class StaffTest {

    private static final String PASSWORD = "correct horse battery";

    /** A logged in member of staff. */
    private record Staff(UUID id, String email, String secret, String token) {}

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    private final String address = "10.9.%d.%d".formatted(ThreadLocalRandom.current().nextInt(256), ThreadLocalRandom.current().nextInt(256));
    private Staff admin;

    @BeforeEach
    void anAdmin() throws Exception {
        var email = email();
        jdbc.sql("WITH u AS (INSERT INTO users (email, password_hash) VALUES (?, ?) RETURNING id) INSERT INTO user_roles (user_id, role_code) SELECT id, 'ADMIN' FROM u")
                .params(email, new BCryptPasswordEncoder(4).encode(PASSWORD)).update();
        admin = login(email, PASSWORD);
    }

    @Test
    void aColleagueChoosesAPasswordWithALinkThatWorksOnce() throws Exception {
        var email = email();
        var token = link(as(admin, "/staff", "\"name\": \"Nila Kumar\", \"email\": \"" + email.toUpperCase() + "\", ", code(admin)));
        var row = "$[?(@.email == '" + email + "')]";
        staff().andExpect(jsonPath(row + ".state", contains("INVITED"))).andExpect(jsonPath(row + ".name", contains("Nila Kumar")))
                .andExpect(jsonPath("$[?(@.you == true)].email", contains(admin.email)));
        assertThat(jdbc.sql("SELECT count(*) FROM staff_invitations WHERE token_hash = ?").param(token).query(Integer.class).single()).isZero();

        accept(token, "short").andExpect(jsonPath("$.code").value("PASSWORD_WEAK"));
        accept("another", PASSWORD).andExpect(jsonPath("$.code").value("LINK_NOT_VALID"));
        accept(token, PASSWORD).andExpect(status().isOk()).andExpect(jsonPath("$.email").value(email));
        accept(token, "another long password").andExpect(status().isNotFound());
        var nila = login(email, PASSWORD);
        staff().andExpect(jsonPath(row + ".state", contains("ACTIVE")));
        assertThat(acts(nila.id)).containsExactly("STAFF_ADDED", "STAFF_PASSWORD_SET", "STAFF_LOGIN");

        // The same email cannot be added twice
        as(admin, "/staff", "\"name\": \"Nila\", \"email\": \"" + email + "\", ", code(admin)).andExpect(jsonPath("$.code").value("EMAIL_IN_USE"));
    }

    @Test
    void everyChangeNeedsAFreshCode() throws Exception {
        var body = "\"name\": \"Somebody\", \"email\": \"" + email() + "\", ";
        as(admin, "/staff", body, code(admin).equals("000000") ? "000001" : "000000").andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("CODE_WRONG"));
        var once = code(admin);
        as(admin, "/staff", body, once).andExpect(status().isOk());
        var other = "\"name\": \"Somebody\", \"email\": \"" + email() + "\", ";
        mvc.perform(request("/api/v1/admin/staff", other, once).header("Authorization", "Bearer " + admin.token)).andExpect(jsonPath("$.code").value("CODE_WRONG"));
    }

    @Test
    void aColleagueWhoLeavesIsOutAtOnceAndCanComeBack() throws Exception {
        var nila = colleague();
        mvc.perform(get("/api/v1/admin/staff").header("Authorization", "Bearer " + nila.token)).andExpect(status().isOk());
        as(admin, "/staff/" + nila.id + "/remove", "", code(admin)).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/admin/staff").header("Authorization", "Bearer " + nila.token)).andExpect(status().isUnauthorized());
        tryLogin(nila.email, PASSWORD, null).andExpect(jsonPath("$.code").value("LOGIN_WRONG"));
        staff().andExpect(jsonPath("$[?(@.email == '" + nila.email + "')]", empty()));
        as(admin, "/staff/" + nila.id + "/remove", "", code(admin)).andExpect(jsonPath("$.code").value("STAFF_NOT_FOUND"));

        var token = link(as(admin, "/staff", "\"name\": \"Nila Kumar\", \"email\": \"" + nila.email + "\", ", code(admin)));
        accept(token, "a new long password").andExpect(status().isOk());
        assertThat(login(nila.email, "a new long password").id).isEqualTo(nila.id);
    }

    @Test
    void aLostAuthenticatorIsReplacedAndTheOldLoginEnds() throws Exception {
        var nila = colleague();
        var token = link(as(admin, "/staff/" + nila.id + "/link", "", code(admin)));
        tryLogin(nila.email, PASSWORD, null).andExpect(jsonPath("$.code").value("LOGIN_WRONG"));
        assertThat(jdbc.sql("SELECT count(*) FROM refresh_tokens WHERE user_id = ? AND revoked_at IS NULL").param(nila.id).query(Integer.class).single()).isZero();
        jdbc.sql("UPDATE staff_invitations SET expires_at = now() - interval '1 minute' WHERE user_id = ?").param(nila.id).update();
        accept(token, PASSWORD).andExpect(jsonPath("$.code").value("LINK_NOT_VALID"));
        staff().andExpect(jsonPath("$[?(@.email == '" + nila.email + "')].state", contains("EXPIRED")));
        accept(link(as(admin, "/staff/" + nila.id + "/link", "", code(admin))), PASSWORD).andExpect(status().isOk());
        assertThat(login(nila.email, PASSWORD).secret).isNotEqualTo(nila.secret);
    }

    @Test
    void nobodyEndsTheOwnAccessAndCustomersAreNotColleagues() throws Exception {
        for (var what : new String[] {"remove", "link"}) {
            as(admin, "/staff/" + admin.id + "/" + what, "", code(admin)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STAFF_SELF"));
        }
        var customer = jdbc.sql("INSERT INTO users (phone) VALUES (?) RETURNING id").param(CompanySteps.newPhone()).query(UUID.class).single();
        as(admin, "/staff/" + customer + "/remove", "", code(admin)).andExpect(jsonPath("$.code").value("STAFF_NOT_FOUND"));
    }

    private Staff colleague() throws Exception {
        var email = email();
        accept(link(as(admin, "/staff", "\"name\": \"Nila Kumar\", \"email\": \"" + email + "\", ", code(admin))), PASSWORD).andExpect(status().isOk());
        return login(email, PASSWORD);
    }

    private static String email() {
        return "staff-" + UUID.randomUUID() + "@example.com";
    }

    private Staff login(String email, String password) throws Exception {
        String secret = JsonPath.read(text(tryLogin(email, password, null)), "$.setupSecret");
        String token = JsonPath.read(text(tryLogin(email, password, TestAuthenticator.code(secret))), "$.accessToken");
        return new Staff(jdbc.sql("SELECT id FROM users WHERE email = ?").param(email).query(UUID.class).single(), email, secret, token);
    }

    private ResultActions tryLogin(String email, String password, String code) throws Exception {
        return mvc.perform(json("/api/v1/auth/login", "{\"email\": \"%s\", \"password\": \"%s\"%s}".formatted(email, password, code == null ? "" : ", \"code\": \"" + code + "\""))
                .header("X-App", "ADMIN_WEB"));
    }

    /** As if half a minute had gone by since the last code. */
    private String code(Staff person) throws Exception {
        jdbc.sql("UPDATE second_factors SET last_used_step = 0 WHERE user_id = ?").param(person.id).update();
        return TestAuthenticator.code(person.secret);
    }

    private ResultActions as(Staff person, String path, String body, String code) throws Exception {
        return mvc.perform(request("/api/v1/admin" + path, body, code).header("Authorization", "Bearer " + person.token));
    }

    private MockHttpServletRequestBuilder request(String path, String body, String code) {
        return json(path, "{" + body + "\"code\": \"" + code + "\"}");
    }

    private ResultActions accept(String token, String password) throws Exception {
        return mvc.perform(json("/api/v1/auth/invitation", "{\"token\": \"%s\", \"password\": \"%s\"}".formatted(token, password)));
    }

    private ResultActions staff() throws Exception {
        return mvc.perform(get("/api/v1/admin/staff").header("Authorization", "Bearer " + admin.token)).andExpect(status().isOk());
    }

    private String link(ResultActions answer) throws Exception {
        return JsonPath.read(text(answer), "$.token");
    }

    private static String text(ResultActions answer) throws Exception {
        return answer.andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
    }

    private java.util.List<String> acts(UUID id) {
        return jdbc.sql("SELECT action FROM audit_logs WHERE entity_type = 'USER' AND entity_id = ? ORDER BY id").param(id).query(String.class).list();
    }

    private MockHttpServletRequestBuilder json(String path, String body) {
        return post(path).contentType(MediaType.APPLICATION_JSON).content(body).with(r -> {
            r.setRemoteAddr(address);
            return r;
        });
    }
}
