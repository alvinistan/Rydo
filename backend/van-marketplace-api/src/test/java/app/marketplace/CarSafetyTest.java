package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** Reports about people in shared cars, blocking somebody, and the emergency button. */
class CarSafetyTest extends CarBookingSteps {

    private static final String CONTACT = "/api/v1/car-sharing/emergency-contact";
    private static final String BLOCKS = "/api/v1/car-sharing/blocks";

    private String id;

    @BeforeEach
    void aPaidSeat() throws Exception {
        id = paid(passenger, 1);
    }

    @Test
    void aReportNamesThePersonOnlyToTheTeam() throws Exception {
        report(passenger, "LOST_ITEM").andExpect(jsonPath("$.code").value("TOPIC_NOT_POSSIBLE"));
        report(owner, "UNSAFE_DRIVING").andExpect(jsonPath("$.code").value("TOPIC_NOT_POSSIBLE"));
        ask(passenger, "{\"topic\":\"RUDE\",\"text\":\"x\"}").andExpect(jsonPath("$.code").value("TOPIC_NOT_POSSIBLE"));
        ask(passenger, "{\"topic\":\"RUDE\",\"carBookingId\":\"%s\"}".formatted(id)).andExpect(status().isCreated());
        var report = id(report(passenger, "MORE_MONEY").andExpect(status().isCreated()).andExpect(jsonPath("$.side").value("PASSENGER")).andExpect(jsonPath("$.carBookingId").value(id)));
        as(admin, get("/api/v1/admin/help/" + report)).andExpect(jsonPath("$.carSharing").value(true)).andExpect(jsonPath("$.about.phone").value(owner.phone())).andExpect(jsonPath("$.about.name").isNotEmpty())
                .andExpect(jsonPath("$.about.carOwnerId").isNotEmpty())
                .andExpect(jsonPath("$.trip.company").isNotEmpty())
                .andExpect(jsonPath("$.about.reports").value(2)).andExpect(jsonPath("$.trip.id").value(trip)).andExpect(jsonPath("$.phone").value(passenger.phone()));
        as(owner, get("/api/v1/help/" + report)).andExpect(status().isNotFound());
        as(owner, get("/api/v1/help?side=PASSENGER")).andExpect(jsonPath("$.length()").value(0));
        // The owner about the passenger, and the answer reaches the owner in the app of the passengers
        var other = id(report(owner, "RUDE").andExpect(status().isCreated()).andExpect(jsonPath("$.side").value("CAR_OWNER")));
        as(admin, post("/api/v1/admin/help/" + other + "/messages").content("{\"text\":\"Thank you\",\"to\":\"PERSON\"}")).andExpect(status().isOk());
        as(owner, get("/api/v1/help?side=PASSENGER")).andExpect(jsonPath("$[0].status").value("ANSWERED"));
        as(owner, get("/api/v1/help?side=DRIVER")).andExpect(jsonPath("$.length()").value(0));
        assertThat(jdbc.sql("SELECT audience FROM notifications WHERE link_id = ?::uuid").param(other).query(String.class).single()).isEqualTo("CAR_OWNER");
    }

    @Test
    void onlyPeopleOfAPaidBookingCanReportOrBlock() throws Exception {
        var unpaid = person("PASSENGER");
        var held = held(unpaid, 2);
        for (var who : List.of(unpaid, owner)) {
            ask(who, "{\"topic\":\"RUDE\",\"carBookingId\":\"%s\"}".formatted(held)).andExpect(status().isNotFound());
            as(who, post(BOOKINGS + "/" + held + "/block")).andExpect(status().isNotFound());
        }
        var stranger = person("PASSENGER");
        report(stranger, "RUDE").andExpect(status().isNotFound());
        as(stranger, post(BOOKINGS + "/" + id + "/block")).andExpect(status().isNotFound());
        emergency(stranger, "carBookingId", id).andExpect(status().isNotFound());
        emergency(passenger, "carTripId", trip).andExpect(status().isNotFound());
        ask(passenger, "{\"topic\":\"RUDE\",\"carBookingId\":\"%s\",\"tripId\":\"%s\"}".formatted(id, trip)).andExpect(jsonPath("$.code").value("ONE_TRIP_ONLY"));
        mvc.perform(get(BLOCKS)).andExpect(status().isUnauthorized());
        mvc.perform(get(CONTACT)).andExpect(status().isUnauthorized());
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO support_tickets (reference, opened_by, side, topic) SELECT 'HP-X', id, 'PASSENGER', 'RUDE' FROM users LIMIT 1").update())
                .isInstanceOf(DataAccessException.class);
    }

    @Test
    void peopleWhoBlockEachOtherDoNotTravelTogether() throws Exception {
        var detail = "/api/v1/car-sharing/trips/" + trip;
        as(passenger, get(detail)).andExpect(status().isOk());
        for (var who : List.of(passenger, owner)) {
            as(who, post(BOOKINGS + "/" + id + "/block")).andExpect(status().isNoContent());
            as(who, post(BOOKINGS + "/" + id + "/block")).andExpect(status().isNoContent());
            // It hides the trip whoever of the two did it, and does not say why.
            as(passenger, get(detail)).andExpect(jsonPath("$.code").value("TRIP_NOT_ON_SALE"));
            book(passenger, key(), 2).andExpect(jsonPath("$.code").value("TRIP_NOT_ON_SALE"));
            as(person("PASSENGER"), get(detail)).andExpect(status().isOk());
            mvc.perform(get(detail)).andExpect(status().isOk());
            var list = as(who, get(BLOCKS)).andExpect(jsonPath("$.length()").value(1));
            as(passenger, get(BLOCKS)).andExpect(jsonPath("$[?(@.name == '')]").isEmpty());
            as(who, delete(BLOCKS + "/" + com.jayway.jsonpath.JsonPath.<String>read(list.andReturn().getResponse().getContentAsString(), "$[0].id"))).andExpect(status().isNoContent());
            as(passenger, get(detail)).andExpect(status().isOk());
        }
        booking(passenger, id).andExpect(jsonPath("$.status").value("CONFIRMED"));
    }

    @Test
    void anEmergencyReachesTheTeamAndTheFamilyWithTheCar() throws Exception {
        as(passenger, get(CONTACT)).andExpect(jsonPath("$.phone").doesNotExist());
        as(passenger, put(CONTACT).content("{\"phone\":\"+94771112233\"}")).andExpect(status().isOk());
        as(passenger, get(CONTACT)).andExpect(jsonPath("$.phone").value("+94771112233"));
        var alarm = id(emergency(passenger, "carBookingId", id).andExpect(status().isOk()).andExpect(jsonPath("$.carTripId").value(trip)));
        assertThat(SENT.remove("+94771112233")).contains("/follow-car#", passenger.phone(), "Colombo - Jaffna");
        // Pressed again, it is the same one, and the family is not told twice.
        emergency(passenger, "carBookingId", id).andExpect(jsonPath("$.id").value(alarm));
        assertThat(SENT).doesNotContainKey("+94771112233");
        assertThat(jdbc.sql("SELECT count(*) FROM cs_share_links WHERE booking_id = ?::uuid AND revoked_at IS NULL").param(id).query(Integer.class).single()).isOne();
        as(admin, get("/api/v1/admin/help/" + alarm)).andExpect(jsonPath("$.about").doesNotExist()).andExpect(jsonPath("$.trip.companyPhone").value(owner.phone()));
        as(admin, post("/api/v1/admin/help/" + alarm + "/van-place")).andExpect(status().isOk()).andExpect(jsonPath("$.at").doesNotExist());
        departs("-1 hour");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + trip + "/location").content("{\"points\":[{\"latitude\":7.5,\"longitude\":80.1,\"accuracyM\":5,\"ageMs\":0}]}")).andExpect(status().isOk());
        as(admin, post("/api/v1/admin/help/" + alarm + "/van-place")).andExpect(jsonPath("$.latitude").value(7.5));
        // The owner has one too, for the trip as a whole.
        emergency(owner, "carTripId", trip).andExpect(status().isOk()).andExpect(jsonPath("$.side").value("CAR_OWNER"));
    }

    private ResultActions report(Person person, String topic) throws Exception {
        return ask(person, "{\"topic\":\"%s\",\"carBookingId\":\"%s\",\"text\":\"What happened\"}".formatted(topic, id));
    }

    private ResultActions ask(Person person, String body) throws Exception {
        return as(person, post("/api/v1/help").content(body));
    }

    private ResultActions emergency(Person person, String what, String id) throws Exception {
        return as(person, post("/api/v1/help/emergency").content("{\"%s\":\"%s\"}".formatted(what, id)));
    }
}
