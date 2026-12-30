package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.Date;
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

@IntegrationTest
@Transactional
class VehicleCatalogueTest {

    private static final String PUBLIC = "/api/v1/vehicle-catalogue";
    private static final String ADMIN = "/api/v1/admin/vehicle-catalogue";
    private static final String SECRET = "test-only-secret-with-32-characters";

    @Autowired
    MockMvc mvc;

    @Autowired
    JdbcClient jdbc;

    @Autowired
    EntityManager entities;

    private UUID admin;

    @BeforeEach
    void createAdmin() {
        admin = jdbc.sql("INSERT INTO users (phone) VALUES ('+94770000001') RETURNING id").query(UUID.class).single();
    }

    @Test
    void everyModelOfTheBriefIsThere() throws Exception {
        var models = jdbc.sql("SELECT b.name || ' ' || m.name FROM vehicle_models m JOIN vehicle_brands b ON b.id = m.brand_id")
                .query(String.class).list();
        assertThat(models).contains(
                "Suzuki Wagon R", "Toyota Dolphin", "Toyota Hiace", "Toyota Hiace KDH", "Nissan Caravan", "Mitsubishi Delica",
                "Suzuki Every", "Daihatsu Hijet", "Nissan Clipper", "Toyota TownAce", "Nissan Vanette", "Mazda Bongo",
                "Toyota Noah", "Toyota Voxy", "Toyota Alphard", "Toyota Super Grandia", "Mercedes-Benz Vito",
                // for car sharing
                "Toyota Prius", "Toyota Axio", "Toyota Allion", "Honda Vezel");
        var codes = jdbc.sql("SELECT model_code FROM vehicle_variants WHERE model_code IS NOT NULL").query(String.class).list();
        assertThat(codes).contains(
                "MH34S", "MH44S", "MH55S", "MH85S", "MH95S", "LH103", "LH113", "LH115", "LH172", "KDH200", "KDH201",
                "KDH202", "KDH220", "KDH222", "E24", "E25", "E26", "L300", "D:5");
        mvc.perform(get(PUBLIC + "/categories")).andExpect(jsonPath("$", hasSize(7)));
        mvc.perform(get(PUBLIC + "/features"))
                .andExpect(jsonPath("$[*].code", hasItem("TYPE_C_CHARGING")))
                .andExpect(jsonPath("$[*].code", hasItem("MUSIC_SYSTEM")))
                .andExpect(jsonPath("$[?(@.code == 'AIRBAGS')].nameTa").value("ஏர்பேக்"));
    }

    @Test
    void noSeatNumberIsInventedAndNoCodeIsCalledConfirmed() {
        assertThat(jdbc.sql("""
                SELECT count(*) FROM vehicle_variants
                WHERE reference_passenger_seats IS NOT NULL OR capacity_status = 'REFERENCE_ONLY' OR code_verified
                """).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT count(*) FROM vehicle_models m WHERE NOT EXISTS (SELECT 1 FROM vehicle_variants v WHERE v.model_id = m.id)")
                .query(Integer.class).single()).isZero();
    }

    @ParameterizedTest
    @CsvSource({"kdh222,1", "wagonr,6", "Wagon R custom,1", "toyota prius,1", "town ace,1", "d:5,1", "zzz,0"})
    void variantsAreFoundTheWayPeopleType(String words, int count) throws Exception {
        mvc.perform(get(PUBLIC + "/variants").param("q", words))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(count)));
    }

    @Test
    void publicListsLeaveOutWhatIsSwitchedOff() throws Exception {
        var honda = id("SELECT id FROM vehicle_brands WHERE name = 'Honda'");
        asAdmin(put(ADMIN + "/brands/" + honda), """
                {"name": "Honda", "active": false}""").andExpect(status().isOk());

        mvc.perform(get(PUBLIC + "/brands")).andExpect(jsonPath("$[*].name", not(hasItem("Honda"))));
        mvc.perform(get(PUBLIC + "/models")).andExpect(jsonPath("$[*].name", not(hasItem("Vezel"))));
        mvc.perform(get(PUBLIC + "/variants").param("q", "vezel")).andExpect(jsonPath("$", hasSize(0)));
        asAdmin(get(ADMIN), null)
                .andExpect(jsonPath("$.brands[?(@.name == 'Honda')].active").value(false))
                .andExpect(jsonPath("$.models[*].name", hasItem("Vezel")));
    }

    @Test
    void adminAddsAndChangesEntriesAndEachChangeIsAudited() throws Exception {
        asAdmin(post(ADMIN + "/brands"), """
                {"name": " Kia ", "active": true}""")
                .andExpect(status().isCreated()).andExpect(jsonPath("$.name").value("Kia"));
        var kia = id("SELECT id FROM vehicle_brands WHERE name = 'Kia'");
        asAdmin(post(ADMIN + "/models"), """
                {"brandId": "%s", "name": "Carnival", "aliases": ["Sedona"], "active": true}""".formatted(kia))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.aliases[0]").value("Sedona"));
        var carnival = id("SELECT id FROM vehicle_models WHERE name = 'Carnival'");
        asAdmin(post(ADMIN + "/variants"), variant(carnival, "\"kv-1\"", "null", "UNKNOWN", false, "null"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.modelCode").value("KV-1"));
        var saved = id("SELECT id FROM vehicle_variants WHERE model_code = 'KV-1'");
        asAdmin(put(ADMIN + "/variants/" + saved), variant(carnival, "\"KV-1\"", "7", "REFERENCE_ONLY", true, "\"Maker's brochure\""))
                .andExpect(status().isOk()).andExpect(jsonPath("$.referencePassengerSeats").value(7));

        var log = jdbc.sql("""
                SELECT action || ' ' || (before_state->>'capacityStatus') || ' ' || (after_state->>'referencePassengerSeats')
                FROM audit_logs WHERE entity_id = ? AND actor_id = ? AND action = 'UPDATE'
                """).params(saved, admin).query(String.class).list();
        assertThat(log).containsExactly("UPDATE UNKNOWN 7");
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE actor_id = ?").param(admin).query(Integer.class).single())
                .isEqualTo(4);
    }

    @Test
    void adminAddsCategoriesAndFeatures() throws Exception {
        asAdmin(post(ADMIN + "/categories"), """
                {"code": "BUS", "name": "Bus", "minPassengerSeats": 17, "maxPassengerSeats": 50, "sortOrder": 8, "active": true}""")
                .andExpect(status().isCreated());
        asAdmin(post(ADMIN + "/categories"), """
                {"code": "ODD", "name": "Odd", "minPassengerSeats": 9, "maxPassengerSeats": 5, "sortOrder": 8, "active": true}""")
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("SEAT_RANGE_INVALID"));
        asAdmin(post(ADMIN + "/features"), """
                {"code": "WIFI", "group": "CONNECTIVITY", "name": "Wi-Fi", "valueType": "BOOLEAN", "active": true}""")
                .andExpect(status().isCreated());
        var wifi = id("SELECT id FROM vehicle_features WHERE code = 'WIFI'");
        asAdmin(put(ADMIN + "/features/" + wifi), """
                {"code": "WIFI", "group": "CONNECTIVITY", "name": "Wi-Fi", "valueType": "NUMBER", "active": true}""")
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("FIELD_CANNOT_CHANGE"));
    }

    @Test
    void seatNumbersAndConfirmedCodesNeedASource() throws Exception {
        var prius = id("SELECT id FROM vehicle_models WHERE name = 'Prius'");
        asAdmin(post(ADMIN + "/variants"), variant(prius, "\"X1\"", "4", "REFERENCE_ONLY", false, "\" \""))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("SOURCE_REQUIRED"));
        asAdmin(post(ADMIN + "/variants"), variant(prius, "\"X1\"", "null", "UNKNOWN", true, "null"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("SOURCE_REQUIRED"));
        asAdmin(post(ADMIN + "/variants"), variant(prius, "null", "null", "UNKNOWN", true, "\"Seen\""))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("MODEL_CODE_REQUIRED"));
        asAdmin(post(ADMIN + "/variants"), variant(prius, "\"X1\"", "4", "UNKNOWN", false, "\"Seen\""))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("CAPACITY_STATUS_MISMATCH"));
        // The database refuses it too, whatever the code above it does.
        assertThatThrownBy(() -> jdbc.sql("""
                INSERT INTO vehicle_variants (model_id, name, reference_passenger_seats, capacity_status) VALUES (?, 'X', 4, 'REFERENCE_ONLY')
                """).param(prius).update()).hasMessageContaining("check constraint");
    }

    @Test
    void duplicatesAreRefusedWhateverTheCapitals() throws Exception {
        asAdmin(post(ADMIN + "/brands"), """
                {"name": "TOYOTA", "active": true}""")
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CATALOGUE_DUPLICATE"));
    }

    @Test
    void badInputNamesTheField() throws Exception {
        asAdmin(post(ADMIN + "/brands"), """
                {"name": " "}""")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.errors[*].field", hasItem("name")))
                .andExpect(jsonPath("$.errors[*].field", hasItem("active")));
        asAdmin(put(ADMIN + "/brands/" + UUID.randomUUID()), """
                {"name": "X", "active": true}""")
                .andExpect(status().isNotFound());
        asAdmin(post(ADMIN + "/categories"), """
                {"code": "bad code", "name": "X", "minPassengerSeats": 1, "maxPassengerSeats": 2, "sortOrder": 1, "active": true}""")
                .andExpect(status().isBadRequest());
    }

    @Test
    void onlyAdminsMayChangeTheCatalogue() throws Exception {
        var brand = """
                {"name": "Kia", "active": true}""";
        mvc.perform(post(ADMIN + "/brands").contentType(MediaType.APPLICATION_JSON).content(brand))
                .andExpect(status().isUnauthorized());
        mvc.perform(get(ADMIN)).andExpect(status().isUnauthorized());
        for (var role : List.of("PASSENGER", "OWNER", "DRIVER")) {
            send(post(ADMIN + "/brands"), brand, token(SECRET, "marketplace", 60, role)).andExpect(status().isForbidden());
        }
        mvc.perform(post(PUBLIC + "/brands").contentType(MediaType.APPLICATION_JSON).content(brand))
                .andExpect(status().isUnauthorized());
    }

    @ParameterizedTest
    @ValueSource(strings = {"other secret", "other issuer", "expired", "not a token", "no signature"})
    void badTokensAreRefused(String fault) throws Exception {
        var token = switch (fault) {
            case "other secret" -> token("another-secret-that-is-32-characters", "marketplace", 60, "ADMIN");
            case "other issuer" -> token(SECRET, "someone", 60, "ADMIN");
            case "expired" -> token(SECRET, "marketplace", -120, "ADMIN");
            case "no signature" -> new com.nimbusds.jwt.PlainJWT(claims("marketplace", 60, "ADMIN")).serialize();
            default -> "abc";
        };
        send(get(ADMIN), null, token)
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("UNAUTHENTICATED"));
    }

    private static String variant(UUID model, String code, String seats, String status, boolean verified, String note) {
        return """
                {"modelId": "%s", "modelCode": %s, "name": "Standard", "referencePassengerSeats": %s, "capacityStatus": "%s",
                 "codeVerified": %s, "sourceNote": %s, "active": true}""".formatted(model, code, seats, status, verified, note);
    }

    private UUID id(String sql) {
        return jdbc.sql(sql).query(UUID.class).single();
    }

    private ResultActions asAdmin(MockHttpServletRequestBuilder request, String body) throws Exception {
        return send(request, body, token(SECRET, "marketplace", 60, "ADMIN"));
    }

    private ResultActions send(MockHttpServletRequestBuilder request, String body, String token) throws Exception {
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(body);
        }
        // Each request starts without loaded entities, as in production.
        entities.flush();
        entities.clear();
        return mvc.perform(request.header("Authorization", "Bearer " + token));
    }

    private String token(String secret, String issuer, int seconds, String role) throws Exception {
        var jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), claims(issuer, seconds, role));
        jwt.sign(new MACSigner(secret));
        return jwt.serialize();
    }

    private JWTClaimsSet claims(String issuer, int seconds, String role) {
        return new JWTClaimsSet.Builder()
                .subject(admin.toString()).issuer(issuer).claim("roles", List.of(role))
                .expirationTime(Date.from(Instant.now().plusSeconds(seconds))).build();
    }
}
