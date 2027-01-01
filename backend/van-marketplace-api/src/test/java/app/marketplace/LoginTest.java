package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.notifications.SmsSender;
import com.jayway.jsonpath.JsonPath;
import jakarta.servlet.http.Cookie;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadLocalRandom;
import java.util.regex.Pattern;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Not transactional on purpose: failed attempts must be saved although the request is refused. */
@IntegrationTest
@Import(LoginTest.Phones.class)
class LoginTest {

    private static final Map<String, String> SENT = new ConcurrentHashMap<>();

    @TestConfiguration
    static class Phones {
        @Bean
        @Primary
        SmsSender testPhones() {
            return SENT::put;
        }
    }

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    private String phone;
    private String address;

    @BeforeEach
    void newPerson() {
        var random = ThreadLocalRandom.current();
        phone = CompanySteps.newPhone();
        address = "10.%d.%d.%d".formatted(random.nextInt(256), random.nextInt(256), random.nextInt(256));
    }

    @Test
    void aNewNumberGetsAPassengerAccountAndTheSameOneNextTime() throws Exception {
        var first = login();
        var me = mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + first.access))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.phone").value(phone))
                .andExpect(jsonPath("$.locale").value("ta"))
                .andExpect(jsonPath("$.roles[0]").value("PASSENGER"))
                .andReturn().getResponse().getContentAsString();
        allowNextSms();
        var second = login();
        mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + second.access))
                .andExpect(jsonPath("$.id").value(JsonPath.<String>read(me, "$.id")));

        mvc.perform(put("/api/v1/me").header("Authorization", "Bearer " + second.access).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullName\": \" Kavitha S \", \"locale\": \"si\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.fullName").value("Kavitha S")).andExpect(jsonPath("$.locale").value("si"));
        mvc.perform(get("/api/v1/admin/business-rules").header("Authorization", "Bearer " + second.access))
                .andExpect(status().isForbidden());
    }

    @Test
    void theMessageIsInThePersonsLanguageAndTheCodeIsNotStored() throws Exception {
        requestCode().andExpect(status().isAccepted()).andExpect(jsonPath("$.resendAfterSeconds").value(60));
        assertThat(SENT.get(phone)).contains("உள்நுழைவுக்");
        var stored = jdbc.sql("SELECT code_hash FROM otp_challenges WHERE phone = ?").param(phone).query(String.class).single();
        assertThat(stored).doesNotContain(code());
    }

    @Test
    void aCodeWorksOnce() throws Exception {
        requestCode();
        verify(code()).andExpect(status().isOk());
        verify(code()).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("CODE_WRONG"));
    }

    @Test
    void afterFiveWrongCodesTheRightOneIsRefusedToo() throws Exception {
        requestCode();
        for (int i = 0; i < 5; i++) {
            verify(wrongCode()).andExpect(status().isUnauthorized());
        }
        verify(code()).andExpect(status().isUnauthorized());
    }

    @Test
    void anOldCodeOrTheCodeBeforeIsRefused() throws Exception {
        requestCode();
        var old = code();
        allowNextSms();
        requestCode();
        if (!old.equals(code())) {
            verify(old).andExpect(status().isUnauthorized());
        }
        jdbc.sql("UPDATE otp_challenges SET expires_at = now() - interval '1 second' WHERE phone = ?").param(phone).update();
        verify(code()).andExpect(status().isUnauthorized());
    }

    @Test
    void allCodesOfOneDayTogetherAreLimited() throws Exception {
        requestCode().andExpect(status().isAccepted());
        var hits = jdbc.sql("SELECT hits FROM rate_limits WHERE bucket LIKE 'sms-total:%'").query(Integer.class).single();
        jdbc.sql("UPDATE rate_limits SET hits = 3000 WHERE bucket LIKE 'sms-total:%'").update();
        try {
            phone = CompanySteps.newPhone();
            requestCode().andExpect(status().isServiceUnavailable()).andExpect(jsonPath("$.code").value("SMS_NOT_AVAILABLE"));
            assertThat(SENT).doesNotContainKey(phone);
        } finally {
            jdbc.sql("UPDATE rate_limits SET hits = ? WHERE bucket LIKE 'sms-total:%'").param(hits).update();
        }
    }

    @Test
    void messagesAreLimitedPerNumberAndPerAddress() throws Exception {
        requestCode().andExpect(status().isAccepted());
        requestCode().andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("TOO_MANY_ATTEMPTS"));
        for (int i = 0; i < 198; i++) {
            phone = CompanySteps.newPhone();
            requestCode().andExpect(status().isAccepted());
        }
        phone = "+94770000009";
        requestCode().andExpect(status().isTooManyRequests());
    }

    @Test
    void aStrangerCannotUseUpTheCodesOfSomeoneElse() throws Exception {
        var own = address;
        address = "10.0.0.1";
        for (int i = 0; i < 7; i++) {
            requestCode();
            allowNextSms();
        }
        requestCode().andExpect(status().isTooManyRequests());
        address = own;
        requestCode().andExpect(status().isAccepted());
        verify(code()).andExpect(status().isOk());
    }

    @Test
    void onlySriLankanMobileNumbersAreAccepted() throws Exception {
        for (var wrong : new String[] {"0771234567", "+94112345678", "+441234567890"}) {
            phone = wrong;
            requestCode().andExpect(status().isBadRequest());
        }
    }

    @Test
    void theRefreshTokenChangesEachTimeAndAStolenOldOneEndsTheSession() throws Exception {
        var session = login();
        var next = refreshed(session.refresh);
        assertThat(next).isNotEqualTo(session.refresh);
        // A repeat within a moment, for example after a lost answer, is fine.
        refresh(session.refresh).andExpect(status().isOk());

        jdbc.sql("UPDATE refresh_tokens SET rotated_at = now() - interval '1 minute' WHERE rotated_at IS NOT NULL AND user_id = ?")
                .param(userId()).update();
        refresh(session.refresh).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("SESSION_ENDED"));
        refresh(next).andExpect(status().isUnauthorized());
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'SESSION_TOKEN_REUSED' AND entity_id = ?")
                .param(userId()).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void logoutAndSuspensionEndTheSession() throws Exception {
        var session = login();
        mvc.perform(json(post("/api/v1/auth/logout"), "{\"refreshToken\": \"%s\"}".formatted(session.refresh)).header("X-App", "MOBILE"))
                .andExpect(status().isNoContent());
        refresh(session.refresh).andExpect(status().isUnauthorized());

        allowNextSms();
        var other = login();
        jdbc.sql("UPDATE users SET status = 'SUSPENDED' WHERE id = ?").param(userId()).update();
        mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + other.access)).andExpect(status().isUnauthorized());
        refresh(other.refresh).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("ACCOUNT_SUSPENDED"));
        allowNextSms();
        requestCode();
        verify(code()).andExpect(status().isForbidden());
    }

    @Test
    void websitesGetTheRefreshTokenOnlyInAProtectedCookie() throws Exception {
        requestCode();
        var response = mvc.perform(json(post("/api/v1/auth/otp/verify"), check(code())).header("X-App", "PASSENGER_WEB"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.refreshToken").doesNotExist()).andReturn().getResponse();
        assertThat(response.getHeader("Set-Cookie"))
                .startsWith("session_passenger_web=").contains("HttpOnly", "Secure", "SameSite=Strict", "Path=/api/v1/auth");
        var cookie = new Cookie("session_passenger_web", response.getCookie("session_passenger_web").getValue());

        mvc.perform(post("/api/v1/auth/refresh").cookie(cookie)).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/auth/refresh").cookie(cookie).header("X-App", "OWNER_WEB")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/auth/refresh").cookie(cookie).header("X-App", "PASSENGER_WEB"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.accessToken").exists());
    }

    @Test
    void oneCodeUsedTwiceAtTheSameMomentWorksOnce() throws Exception {
        requestCode();
        Callable<Integer> attempt = () -> verify(code()).andReturn().getResponse().getStatus();
        try (var pool = Executors.newFixedThreadPool(5)) {
            var results = pool.invokeAll(java.util.Collections.nCopies(5, attempt)).stream().map(f -> f.resultNow()).sorted().toList();
            assertThat(results).containsExactly(200, 401, 401, 401, 401);
        }
    }

    @Test
    void staffNeedPasswordAndAuthenticator() throws Exception {
        var email = "admin-" + UUID.randomUUID() + "@example.com";
        var id = jdbc.sql("INSERT INTO users (email, phone, password_hash) VALUES (?, ?, ?) RETURNING id")
                .params(email, phone, new BCryptPasswordEncoder(4).encode("correct horse battery")).query(UUID.class).single();
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, 'ADMIN')").param(id).update();

        staff(email, "wrong", null).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("LOGIN_WRONG"));
        staff("nobody@example.com", "wrong", null).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("LOGIN_WRONG"));

        var setup = staff(email, "correct horse battery", null).andExpect(status().isOk())
                .andExpect(jsonPath("$.next").value("SET_UP_AUTHENTICATOR")).andExpect(jsonPath("$.accessToken").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        String secret = JsonPath.read(setup, "$.setupSecret");
        var code = TestAuthenticator.code(secret);
        var body = staff(email.toUpperCase(), "correct horse battery", code).andExpect(status().isOk())
                .andExpect(jsonPath("$.next").value("DONE")).andReturn().getResponse().getContentAsString();
        mvc.perform(get("/api/v1/admin/business-rules").header("Authorization", "Bearer " + JsonPath.read(body, "$.accessToken")))
                .andExpect(status().isOk());

        staff(email, "correct horse battery", code).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("CODE_WRONG"));
        staff(email, "correct horse battery", null)
                .andExpect(jsonPath("$.next").value("ENTER_CODE")).andExpect(jsonPath("$.setupSecret").doesNotExist());

        // The same person with only an SMS code has no staff rights.
        mvc.perform(get("/api/v1/admin/business-rules").header("Authorization", "Bearer " + login().access)).andExpect(status().isForbidden());
    }

    @Test
    void passwordGuessingIsStopped() throws Exception {
        var email = "guess-" + UUID.randomUUID() + "@example.com";
        for (int i = 0; i < 10; i++) {
            staff(email, "wrong", null).andExpect(status().isUnauthorized());
        }
        staff(email, "wrong", null).andExpect(status().isTooManyRequests());
    }

    @Test
    void theDatabaseKeepsOneAccountPerNumber() throws Exception {
        login();
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO users (phone) VALUES (?)").param(phone).update()).hasMessageContaining("users");
    }

    private record Tokens(String access, String refresh) {}

    private Tokens login() throws Exception {
        requestCode().andExpect(status().isAccepted());
        var body = verify(code()).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return new Tokens(JsonPath.read(body, "$.accessToken"), JsonPath.read(body, "$.refreshToken"));
    }

    private ResultActions requestCode() throws Exception {
        return mvc.perform(json(post("/api/v1/auth/otp/request"), "{\"phone\": \"%s\", \"locale\": \"ta\"}".formatted(phone)));
    }

    private ResultActions verify(String code) throws Exception {
        return mvc.perform(json(post("/api/v1/auth/otp/verify"), check(code)).header("X-App", "MOBILE"));
    }

    private String check(String code) {
        return "{\"phone\": \"%s\", \"code\": \"%s\", \"locale\": \"ta\"}".formatted(phone, code);
    }

    private ResultActions refresh(String token) throws Exception {
        return mvc.perform(json(post("/api/v1/auth/refresh"), "{\"refreshToken\": \"%s\"}".formatted(token)).header("X-App", "MOBILE"));
    }

    private String refreshed(String token) throws Exception {
        return JsonPath.read(refresh(token).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$.refreshToken");
    }

    private ResultActions staff(String email, String password, String code) throws Exception {
        var extra = code == null ? "" : ", \"code\": \"" + code + "\"";
        return mvc.perform(json(post("/api/v1/auth/login"), "{\"email\": \"%s\", \"password\": \"%s\"%s}".formatted(email, password, extra))
                .header("X-App", "ADMIN_WEB"));
    }

    private MockHttpServletRequestBuilder json(MockHttpServletRequestBuilder request, String body) {
        return request.contentType(MediaType.APPLICATION_JSON).content(body).with(r -> {
            r.setRemoteAddr(address);
            return r;
        });
    }

    private String code() {
        var matcher = Pattern.compile("\\b[0-9]{6}\\b").matcher(SENT.get(phone));
        assertThat(matcher.find()).isTrue();
        return matcher.group();
    }

    private String wrongCode() {
        return code().equals("000000") ? "000001" : "000000";
    }

    private UUID userId() {
        return jdbc.sql("SELECT id FROM users WHERE phone = ?").param(phone).query(UUID.class).single();
    }

    private void allowNextSms() {
        jdbc.sql("DELETE FROM rate_limits WHERE bucket LIKE 'sms-minute:%'").update();
    }
}
