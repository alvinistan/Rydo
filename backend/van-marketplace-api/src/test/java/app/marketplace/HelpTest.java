package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.support.TeamAlarm;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataAccessException;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.ResultActions;

/** Questions of passengers, problems of drivers, and emergencies. */
class HelpTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    @Autowired
    TeamAlarm alarm;

    private Person priya;
    private String trip;
    private String booking;

    @BeforeEach
    void aPaidBooking() throws Exception {
        priya = person("PASSENGER");
        trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        booking = paid(priya, trip, false, 3);
    }

    @Test
    void aPassengerAsksAndTheTeamAnswers() throws Exception {
        ask(priya, "{\"topic\":\"LOST_ITEM\",\"bookingId\":\"%s\",\"text\":\" \"}".formatted(booking)).andExpect(jsonPath("$.code").value("MESSAGE_NEEDED"));
        ask(priya, "{\"topic\":\"LATE\",\"bookingId\":\"%s\",\"text\":\"x\"}".formatted(booking)).andExpect(jsonPath("$.code").value("TOPIC_NOT_POSSIBLE"));
        var id = read(ask(priya, "{\"topic\":\"LOST_ITEM\",\"bookingId\":\"%s\",\"text\":\"My bag is in the van\"}".formatted(booking)).andExpect(status().isCreated()), "$.id");

        as(admin, get("/api/v1/admin/help/" + id)).andExpect(jsonPath("$.phone").value(priya.phone())).andExpect(jsonPath("$.trip.id").value(trip))
                .andExpect(jsonPath("$.bookingReference").isNotEmpty()).andExpect(jsonPath("$.trip.companyPhone").value(owner.phone()));
        answer(id, "Asked the driver", true).andExpect(jsonPath("$.status").value("OPEN"));
        assertThat(told(priya, "PASSENGER")).doesNotContain("HELP_ANSWERED");
        answer(id, "The driver has your bag", false).andExpect(jsonPath("$.status").value("ANSWERED"));
        assertThat(told(priya, "PASSENGER")).contains("HELP_ANSWERED");

        // Notes of the team and names of the staff stay with the team.
        as(priya, get("/api/v1/help?side=PASSENGER")).andExpect(jsonPath("$[0].messages.length()").value(2)).andExpect(jsonPath("$[0].messages[1].text").value("The driver has your bag"));
        write(priya, id, "Thank you").andExpect(jsonPath("$.status").value("OPEN")).andExpect(jsonPath("$.messages.length()").value(3));
        as(admin, json(post("/api/v1/admin/help/" + id + "/close"), "{\"text\":\"Done\"}")).andExpect(jsonPath("$.status").value("CLOSED")).andExpect(jsonPath("$.messages.length()").value(5));
        write(priya, id, "One more thing").andExpect(jsonPath("$.code").value("HELP_CLOSED"));
        answer(id, "Too late", false).andExpect(jsonPath("$.code").value("HELP_CLOSED"));
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM support_messages WHERE ticket_id = ?::uuid").param(id).update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void nobodyReadsOrUsesWhatBelongsToOthers() throws Exception {
        var id = read(ask(priya, "{\"topic\":\"DRIVER_OR_VAN\",\"bookingId\":\"%s\",\"text\":\"He drove too fast\"}".formatted(booking)), "$.id");
        var stranger = person("PASSENGER");
        for (var other : List.of(stranger, owner, driverOf(trip))) {
            as(other, get("/api/v1/help/" + id)).andExpect(status().isNotFound());
            write(other, id, "x").andExpect(status().isNotFound());
            as(other, get("/api/v1/admin/help/" + id)).andExpect(status().isForbidden());
            as(other, get("/api/v1/admin/help?status=OPEN")).andExpect(status().isForbidden());
        }
        ask(stranger, "{\"topic\":\"BOOKING\",\"bookingId\":\"%s\",\"text\":\"x\"}".formatted(booking)).andExpect(status().isNotFound());
        ask(stranger, "{\"topic\":\"LATE\",\"tripId\":\"%s\"}".formatted(trip)).andExpect(status().isNotFound());
        emergency(stranger, "tripId", trip).andExpect(status().isNotFound());
        emergency(stranger, "bookingId", booking).andExpect(status().isNotFound());
        // What a passenger writes about a company does not reach the company.
        assertThat(told(owner, "COMPANY")).doesNotContain("DRIVER_PROBLEM", "DRIVER_EMERGENCY");
    }

    @Test
    void aDriverReportsAProblemWithOneTap() throws Exception {
        var driver = driverOf(trip);
        ask(driver, "{\"topic\":\"BREAKDOWN\",\"tripId\":\"%s\"}".formatted(trip)).andExpect(status().isCreated()).andExpect(jsonPath("$.side").value("DRIVER"));
        ask(driver, "{\"topic\":\"PAYMENT\",\"tripId\":\"%s\",\"text\":\"x\"}".formatted(trip)).andExpect(jsonPath("$.code").value("TOPIC_NOT_POSSIBLE"));
        assertThat(told(owner, "COMPANY")).contains("DRIVER_PROBLEM");
        as(driver, get("/api/v1/help?side=PASSENGER")).andExpect(jsonPath("$.length()").value(0));
    }

    @Test
    void anEmergencyRingsUntilSomebodyTakesIt() throws Exception {
        var phone = CompanySteps.newPhone();
        var phones = "/api/v1/admin/emergency-phones";
        var input = "{\"name\":\"Night shift\",\"phone\":\"%s\",\"locale\":\"en\"}".formatted(phone);
        as(priya, get(phones)).andExpect(status().isForbidden());
        as(admin, json(post(phones), input)).andExpect(status().isCreated()).andExpect(jsonPath("$[?(@.phone == '" + phone + "')].name").value("Night shift"));
        as(admin, json(post(phones), input)).andExpect(jsonPath("$.code").value("PHONE_KNOWN"));

        var id = read(emergency(priya, "bookingId", booking), "$.id");
        alarm.ring();
        assertThat(SENT.get(phone)).contains("Emergency").contains("admin website").doesNotContain(priya.phone());
        SENT.remove(phone);
        alarm.ring();
        assertThat(SENT).as("once in 5 minutes").doesNotContainKey(phone);
        later(id);
        alarm.ring();
        assertThat(SENT).containsKey(phone);

        as(admin, get("/api/v1/admin/help?status=OPEN")).andExpect(jsonPath("$[?(@.id == '" + id + "' && @.takenAt)]").isEmpty());
        as(priya, post("/api/v1/admin/help/" + id + "/take")).andExpect(status().isForbidden());
        as(admin, post("/api/v1/admin/help/" + id + "/take")).andExpect(jsonPath("$.takenAt").isNotEmpty());
        SENT.remove(phone);
        later(id);
        alarm.ring();
        assertThat(SENT).as("taken").doesNotContainKey(phone);

        // Pressed again, it rings again.
        emergency(priya, "bookingId", booking).andExpect(status().isOk());
        as(admin, get("/api/v1/admin/help/" + id)).andExpect(jsonPath("$.takenAt").doesNotExist());
        alarm.ring();
        assertThat(SENT).containsKey(phone);
        answer(id, "We are calling you", false).andExpect(jsonPath("$.takenAt").isNotEmpty());

        var question = read(ask(priya, "{\"topic\":\"OTHER\",\"text\":\"A question\"}"), "$.id");
        as(admin, post("/api/v1/admin/help/" + question + "/take")).andExpect(jsonPath("$.code").value("NOT_AN_EMERGENCY"));
        var onTheList = jdbc.sql("SELECT id FROM emergency_phones WHERE phone = ?").param(phone).query(java.util.UUID.class).single();
        as(admin, delete(phones + "/" + onTheList)).andExpect(status().isNoContent());
        as(admin, get(phones)).andExpect(jsonPath("$[?(@.phone == '" + phone + "')]").isEmpty());
    }

    private void later(String id) {
        jdbc.sql("UPDATE support_tickets SET alarmed_at = alarmed_at - interval '6 minutes' WHERE id = ?::uuid").param(id).update();
    }

    @Test
    void anEmergencyComesFirstAndIsOneHoweverOftenTheButtonIsPressed() throws Exception {
        var driver = driverOf(trip);
        try (var threads = Executors.newFixedThreadPool(4)) {
            Callable<Integer> press = () -> emergency(driver, "tripId", trip).andReturn().getResponse().getStatus();
            for (var result : threads.invokeAll(List.of(press, press, press, press))) {
                assertThat(result.get()).isEqualTo(200);
            }
        }
        var id = read(emergency(driver, "tripId", trip), "$.id");
        assertThat(jdbc.sql("SELECT count(*) FROM support_tickets WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isOne();
        assertThat(told(owner, "COMPANY").stream().filter("DRIVER_EMERGENCY"::equals)).hasSize(1);
        ask(priya, "{\"topic\":\"OTHER\",\"text\":\"A question\"}").andExpect(status().isCreated());
        as(admin, get("/api/v1/admin/help?status=OPEN")).andExpect(jsonPath("$[0].topic").value("EMERGENCY"));
        as(admin, get("/api/v1/admin/dashboard")).andExpect(jsonPath("$.emergencies.count").isNumber()).andExpect(jsonPath("$.emergencies.oldest").isNotEmpty());

        // The place of the van is seen only now, and every look is written down.
        vanPlace(id).andExpect(status().isOk()).andExpect(jsonPath("$.latitude").doesNotExist());
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'SEE_PLACE' AND entity_id = ?::uuid").param(id).query(Integer.class).single()).isOne();
        as(admin, json(post("/api/v1/admin/help/" + id + "/close"), "{\"text\":\"Police were there\"}")).andExpect(status().isOk());
        vanPlace(id).andExpect(jsonPath("$.code").value("PLACE_NOT_SHOWN"));
        // After that a new one is possible.
        assertThat(read(emergency(driver, "tripId", trip), "$.id")).isNotEqualTo(id);
    }

    @Test
    void aPassengerCanRaiseAnEmergencyWithOrWithoutABooking() throws Exception {
        emergency(priya, "bookingId", booking).andExpect(status().isOk()).andExpect(jsonPath("$.tripId").value(trip));
        as(person("PASSENGER"), json(post("/api/v1/help/emergency"), "{}")).andExpect(status().isOk());
        // It may be about the driver or the company.
        assertThat(told(owner, "COMPANY")).doesNotContain("DRIVER_EMERGENCY");
    }

    private ResultActions ask(Person person, String body) throws Exception {
        return as(person, json(post("/api/v1/help"), body));
    }

    private ResultActions emergency(Person person, String what, String id) throws Exception {
        return as(person, json(post("/api/v1/help/emergency"), "{\"%s\":\"%s\"}".formatted(what, id)));
    }

    private ResultActions write(Person person, String id, String text) throws Exception {
        return as(person, json(post("/api/v1/help/" + id + "/messages"), "{\"text\":\"%s\"}".formatted(text)));
    }

    private ResultActions answer(String id, String text, boolean internal) throws Exception {
        return as(admin, json(post("/api/v1/admin/help/" + id + "/messages"), "{\"text\":\"%s\",\"to\":\"%s\"}".formatted(text, internal ? "TEAM" : "PERSON")));
    }

    private ResultActions vanPlace(String id) throws Exception {
        return as(admin, post("/api/v1/admin/help/" + id + "/van-place"));
    }

    private static org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder json(
            org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder request, String body) {
        return request.contentType(MediaType.APPLICATION_JSON).content(body);
    }
}
