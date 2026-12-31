package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.matchesPattern;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.SerializationFeature;
import tools.jackson.databind.json.JsonMapper;

@IntegrationTest
class ApiFoundationTest {

    @Autowired
    MockMvc mvc;

    @Test
    void configIsPublicAndComesFromSettings() throws Exception {
        mvc.perform(get("/api/v1/config"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.brandName").value("Test Brand"))
                .andExpect(jsonPath("$.currency").value("LKR"))
                .andExpect(jsonPath("$.timeZone").value("Asia/Colombo"))
                .andExpect(jsonPath("$.languages[1]").value("ta"));
    }

    @ParameterizedTest
    @ValueSource(strings = {"/actuator/health", "/actuator/health/liveness", "/actuator/health/readiness"})
    void healthIsUpAndHidesDetails(String path) throws Exception {
        mvc.perform(get(path))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"))
                .andExpect(jsonPath("$.components").doesNotExist());
    }

    @ParameterizedTest
    @ValueSource(strings = {"/api/v1/unknown", "/actuator/env", "/actuator/metrics", "/"})
    void everythingElseRefusesAnonymousCallers(String path) throws Exception {
        mvc.perform(get(path))
                .andExpect(status().isUnauthorized())
                .andExpect(content().contentType("application/problem+json"))
                .andExpect(jsonPath("$.code").value("UNAUTHENTICATED"))
                .andExpect(jsonPath("$.requestId").isNotEmpty());
    }

    @Test
    void publicPathsAreReadOnly() throws Exception {
        mvc.perform(post("/api/v1/config")).andExpect(status().isUnauthorized());
    }

    @Test
    @WithMockUser(username = "00000000-0000-0000-0000-000000000000")
    void loggedInCallersAreRefusedUntilAnEndpointIsOpened() throws Exception {
        mvc.perform(get("/api/v1/unknown"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test
    void requestIdIsKeptWhenSafeAndReplacedWhenNot() throws Exception {
        mvc.perform(get("/api/v1/config").header("X-Request-Id", "app-12345678"))
                .andExpect(header().string("X-Request-Id", "app-12345678"));
        mvc.perform(get("/api/v1/config").header("X-Request-Id", "bad id\" injected"))
                .andExpect(header().string("X-Request-Id", not("bad id\" injected")))
                .andExpect(header().string("X-Request-Id", matchesPattern("[0-9a-f-]{36}")));
    }

    @Test
    void onlyKnownWebOriginsAreAllowed() throws Exception {
        mvc.perform(options("/api/v1/config")
                        .header("Origin", "http://localhost:5173")
                        .header("Access-Control-Request-Method", "GET"))
                .andExpect(header().string("Access-Control-Allow-Origin", "http://localhost:5173"));
        mvc.perform(options("/api/v1/config")
                        .header("Origin", "https://evil.example")
                        .header("Access-Control-Request-Method", "GET"))
                .andExpect(status().isForbidden());
    }

    /**
     * The web and mobile clients are generated from the saved contract. After an intended API change, run
     * {@code mvn test -Dtest=ApiFoundationTest -Dopenapi.update=true} and regenerate the clients.
     */
    @Test
    void savedContractMatchesTheApi() throws Exception {
        var json = JsonMapper.builder()
                .enable(SerializationFeature.INDENT_OUTPUT)
                .enable(SerializationFeature.ORDER_MAP_ENTRIES_BY_KEYS)
                .build();
        var body = mvc.perform(get("/api/v1/openapi.json"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        var current = json.writeValueAsString(json.readValue(body, java.util.TreeMap.class)) + "\n";
        var saved = Path.of("../../packages/api-client/openapi.json");
        if (Boolean.getBoolean("openapi.update")) {
            Files.createDirectories(saved.getParent());
            Files.writeString(saved, current);
        }
        assertThat(saved).content().isEqualTo(current);
    }
}
