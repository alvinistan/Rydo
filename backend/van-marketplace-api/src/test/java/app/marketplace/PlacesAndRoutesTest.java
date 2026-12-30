package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.security.AccessTokens;
import app.marketplace.routes.Routes;
import com.jayway.jsonpath.JsonPath;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

@IntegrationTest
@Transactional
class PlacesAndRoutesTest {

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    @Autowired
    AccessTokens tokens;

    @Autowired
    Routes routes;

    private String admin;
    private String owner;

    @BeforeEach
    void people() {
        admin = person("+94770000001", "ADMIN");
        owner = company("+94770000002");
    }

    @Test
    void everyPlaceOfTheBriefIsThereInThreeLanguages() {
        var seeds = List.of(
                "Jaffna", "Colombo", "Bandaranaike International Airport", "Kilinochchi", "Vavuniya", "Anuradhapura", "Kandy", "Kurunegala",
                "Galle", "Matara", "Trincomalee", "Batticaloa", "Mannar", "Mullaitivu", "Point Pedro", "Chavakachcheri", "Nallur", "Homagama");
        assertThat(jdbc.sql("SELECT name_en FROM locations WHERE geo IS NOT NULL AND name_ta IS NOT NULL AND name_si IS NOT NULL")
                .query(String.class).list()).containsAll(seeds);
        assertThat(count("location_type = 'PROVINCE'")).isEqualTo(9);
        assertThat(count("location_type = 'DISTRICT'")).isEqualTo(25);
        assertThat(count("geo IS NOT NULL AND NOT (ST_Y(geo::geometry) BETWEEN 5.8 AND 10 AND ST_X(geo::geometry) BETWEEN 79.4 AND 82)")).isZero();
    }

    @ParameterizedTest
    @CsvSource({
        "jaff,Jaffna", "JAFFNA,Jaffna", "யாழ்,Jaffna", "යාප,Jaffna", "Jafna,Jaffna", "BIA,Bandaranaike International Airport",
        "trinco,Trincomalee", "colombo,Colombo", "pettah,Colombo Central Bus Stand",
    })
    void aPlaceIsFoundInEveryLanguageAndWithSmallMistakes(String words, String first) throws Exception {
        mvc.perform(get("/api/v1/places").param("q", words)).andExpect(status().isOk()).andExpect(jsonPath("$[0].nameEn").value(first));
    }

    @Test
    void searchTreatsSignsAsLettersAndStartsWithTheMainPlaces() throws Exception {
        mvc.perform(get("/api/v1/places").param("q", "%")).andExpect(jsonPath("$", empty()));
        var main = mvc.perform(get("/api/v1/places")).andExpect(jsonPath("$", hasSize(3))).andReturn().getResponse().getContentAsString();
        mvc.perform(get("/api/v1/places/" + JsonPath.read(main, "$[0].id"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.nameEn").value(JsonPath.<String>read(main, "$[0].nameEn")));
        mvc.perform(get("/api/v1/places").param("q", "x".repeat(61))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/places").param("q", "northern")).andExpect(jsonPath("$[*].type", not(hasItem("PROVINCE"))));
    }

    @Test
    void theNearestPlaceComesFirst() throws Exception {
        mvc.perform(get("/api/v1/places/nearby").param("latitude", "9.675").param("longitude", "80.03"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].nameEn").value("Nallur"));
        mvc.perform(get("/api/v1/places/nearby").param("latitude", "51.5").param("longitude", "0.1")).andExpect(status().isBadRequest());
    }

    @Test
    void aCompanyHasItsOwnStopsAndNobodyElseSeesThem() throws Exception {
        var stop = as(owner, post("/api/v1/owner/stops"), stop("Office in Nallur", ", \"latitude\": 9.67, \"longitude\": 80.02"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.positionSource").value("COMPANY")).andReturn();
        String id = JsonPath.read(stop.getResponse().getContentAsString(), "$.id");
        as(owner, put("/api/v1/owner/stops/" + id), stop("Office", "")).andExpect(status().isOk())
                .andExpect(jsonPath("$.positionSource").value("TOWN")).andExpect(jsonPath("$.townEn").value("Jaffna"));
        as(owner, post("/api/v1/owner/stops"), stop("Half", ", \"latitude\": 9.67")).andExpect(status().isUnprocessableContent());

        var other = company("+94770000003");
        as(other, get("/api/v1/owner/stops"), "").andExpect(jsonPath("$", empty()));
        as(other, put("/api/v1/owner/stops/" + id), stop("Mine", "")).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/places").param("q", "office")).andExpect(jsonPath("$", empty()));
        mvc.perform(get("/api/v1/places/" + UUID.randomUUID())).andExpect(status().isUnprocessableContent());
        // Nor can a stranger use it for a route.
        mvc.perform(get("/api/v1/routes/travel").param("from", id).param("to", place("Colombo").toString()))
                .andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("PLACE_UNKNOWN"));
        as(admin, get("/api/v1/admin/places"), "").andExpect(jsonPath("$.places[?(@.id == '" + id + "')].companyName").value("Test Travels"));
        as(owner, post("/api/v1/owner/stops"), stop("office", "")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PLACE_EXISTS"));
    }

    @Test
    void anAdminChecksPositionsAndSwitchesPlacesOff() throws Exception {
        var nallur = place("Nallur");
        var body = """
                {"type": "TOWN", "parentId": "%s", "nameEn": "Nallur", "nameTa": "நல்லூர்", "nameSi": "නල්ලූර්", "aliases": "",
                 "latitude": %s, "longitude": 80.0296, "positionChecked": %s, "featured": false, "active": %s}""";
        var district = area("Jaffna");
        as(admin, put("/api/v1/admin/places/" + nallur), body.formatted(district, "9.6745", false, true)).andExpect(jsonPath("$.positionSource").value("ESTIMATE"));
        as(admin, put("/api/v1/admin/places/" + nallur), body.formatted(district, "9.6745", true, true)).andExpect(jsonPath("$.positionSource").value("ADMIN"));
        as(admin, put("/api/v1/admin/places/" + nallur), body.formatted(place("Jaffna"), "9.6745", true, true)).andExpect(status().isUnprocessableContent());
        as(admin, put("/api/v1/admin/places/" + nallur), body.formatted(district, "9.6745", true, false)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/places").param("q", "nallur")).andExpect(jsonPath("$[*].nameEn", not(hasItem("Nallur"))));
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE entity_id = ?").param(nallur).query(Integer.class).single()).isEqualTo(3);
        as(owner, get("/api/v1/admin/places"), "").andExpect(status().isForbidden());
        as(owner, get("/api/v1/admin/routes"), "").andExpect(status().isForbidden());
    }

    @Test
    void distancesAreEstimatesUntilAnAdminKnowsBetter() throws Exception {
        // A pair that no other test travels, because trips keep their routes.
        var from = place("Matara");
        var to = place("Mannar");
        var travel = get("/api/v1/routes/travel").param("from", from.toString()).param("to", to.toString());
        var answer = mvc.perform(travel).andExpect(jsonPath("$.estimated").value(true)).andReturn().getResponse().getContentAsString();
        assertThat(JsonPath.<Integer>read(answer, "$.distanceKm")).isBetween(330, 480);
        assertThat(jdbc.sql("SELECT count(*) FROM routes WHERE origin_id = ?").param(from).query(Integer.class).single()).isZero();

        var route = routes.between(from, to);
        assertThat(routes.between(from, to)).isEqualTo(route);
        as(admin, put("/api/v1/admin/routes"), "{\"originId\": \"%s\", \"destinationId\": \"%s\", \"distanceKm\": 396, \"minutes\": 480}".formatted(from, to))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(route.id().toString())).andExpect(jsonPath("$.estimated").value(false));
        mvc.perform(travel).andExpect(jsonPath("$.distanceKm").value(396)).andExpect(jsonPath("$.estimated").value(false));
        as(admin, get("/api/v1/admin/routes"), "").andExpect(jsonPath("$[?(@.origin == 'Matara')]", hasSize(1)));
        mvc.perform(get("/api/v1/routes/travel").param("from", from.toString()).param("to", from.toString()))
                .andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("SAME_PLACE"));
    }

    private String stop(String name, String position) {
        return "{\"townId\": \"%s\", \"name\": \"%s\", \"active\": true%s}".formatted(place("Jaffna"), name, position);
    }

    private UUID place(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND geo IS NOT NULL").param(name).query(UUID.class).single();
    }

    private UUID area(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND location_type = 'DISTRICT'").param(name).query(UUID.class).single();
    }

    private int count(String where) {
        return jdbc.sql("SELECT count(*) FROM locations WHERE " + where).query(Integer.class).single();
    }

    private ResultActions as(String token, MockHttpServletRequestBuilder request, String body) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + token).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private String person(String phone, String role) {
        return tokens.issue(user(phone, role), List.of(role));
    }

    private String company(String phone) {
        var id = user(phone, "OWNER");
        jdbc.sql("""
                INSERT INTO owners (user_id, owner_type, display_name, legal_name, contact_phone)
                VALUES (?, 'INDIVIDUAL', 'Test Travels', 'Test Person', ?)
                """).params(id, phone).update();
        return tokens.issue(id, List.of("OWNER"));
    }

    private UUID user(String phone, String role) {
        var id = jdbc.sql("INSERT INTO users (phone) VALUES (?) RETURNING id").param(phone).query(UUID.class).single();
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, ?)").params(id, role).update();
        return id;
    }
}
