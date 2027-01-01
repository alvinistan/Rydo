package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.lessThanOrEqualTo;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** A passenger asks the owner to stop at another place. */
class CarPlacesTest extends CarBookingSteps {

    @Test
    void thePlaceBecomesAStopWhenTheOwnerAgrees() throws Exception {
        var early = person("PASSENGER");
        var before = stops();
        var booked = paid(early, 1);
        ask(passenger, "Kelaniya", true).andExpect(status().isCreated()).andExpect(jsonPath("$[0].status").value("SENT")).andExpect(jsonPath("$[0].extraKm", lessThanOrEqualTo(5)))
                .andExpect(jsonPath("$[0].name").doesNotExist()).andExpect(jsonPath("$[0].stopId").doesNotExist());
        assertThat(told(owner, "CAR_OWNER")).endsWith("CAR_PLACE_ASKED");
        var request = JsonPath.<String>read(ofTrip(owner).andExpect(status().isOk()).andExpect(jsonPath("$[0].name").value("Test Person")).andReturn().getResponse().getContentAsString(), "$[0].id");

        answer(owner, request, "accept").andExpect(status().isOk()).andExpect(jsonPath("$[0].status").value("ACCEPTED"));
        assertThat(told(passenger, "PASSENGER")).endsWith("CAR_PLACE_ADDED");
        // In the order of travel, and nobody else gets another time.
        assertThat(stops()).hasSize(4).containsAll(before);
        assertThat(stops().get(1)).startsWith("Kelaniya");
        assertThat(jdbc.sql("SELECT array_agg(stop_no ORDER BY planned_at)::text FROM cs_trip_stops WHERE trip_id = ?::uuid").param(trip).query(String.class).single()).isEqualTo("{1,2,3,4}");
        mvc.perform(get("/api/v1/car-sharing/trips?from=" + place("Kelaniya") + "&to=" + place("Jaffna") + "&date=" + day(3) + "&passengers=1"))
                .andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].pickup.place.nameEn").value("Kelaniya"));
        as(passenger, get(ofPassenger())).andExpect(jsonPath("$[0].stopId").value(stop(1)));
        answer(owner, request, "refuse").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PLACE_ANSWERED"));
        as(early, get(BOOKINGS + "/" + booked)).andExpect(jsonPath("$.pickup.place.nameEn").value("Colombo"));
    }

    @Test
    void theOwnerSaysNo() throws Exception {
        ask(passenger, "Kelaniya", true).andExpect(status().isCreated());
        var request = JsonPath.<String>read(ofTrip(owner).andReturn().getResponse().getContentAsString(), "$[0].id");
        answer(owner, request, "refuse").andExpect(jsonPath("$[0].status").value("REFUSED"));
        assertThat(told(passenger, "PASSENGER")).endsWith("CAR_PLACE_REFUSED");
        assertThat(stops()).hasSize(3);
        ask(passenger, "Kelaniya", true).andExpect(jsonPath("$.code").value("PLACE_ASKED"));
    }

    @Test
    void someQuestionsAreNotAsked() throws Exception {
        ask(passenger, "Kandy", true).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PLACE_TOO_FAR"));
        ask(passenger, "Vavuniya", true).andExpect(jsonPath("$.code").value("PLACE_THERE"));
        ask(owner, "Kelaniya", true).andExpect(jsonPath("$.code").value("OWN_TRIP"));
        mvc.perform(get(ofPassenger())).andExpect(status().isUnauthorized());
        for (var stranger : List.of(passenger, admin)) {
            ofTrip(stranger).andExpect(status().isNotFound());
            as(stranger, post(MINE + "/" + trip + "/stops").content(stopInput("Kelaniya"))).andExpect(status().isNotFound());
        }
        as(owner, post(MINE + "/" + trip + "/unpublish")).andExpect(status().isOk());
        ask(passenger, "Kelaniya", true).andExpect(status().isNotFound());
    }

    @Test
    void theOwnerAddsAPlace() throws Exception {
        // The owner knows how far it is.
        as(owner, post(MINE + "/" + trip + "/stops").content(stopInput("Dambulla"))).andExpect(status().isOk()).andExpect(jsonPath("$.stops", hasSize(4)))
                .andExpect(jsonPath("$.stops[1].place.nameEn").value("Dambulla"));
        departs("-1 hour");
        as(owner, post(MINE + "/" + trip + "/stops").content(stopInput("Kelaniya"))).andExpect(status().isConflict());
    }

    private String ofPassenger() {
        return "/api/v1/car-sharing/trips/" + trip + "/place-requests";
    }

    private String stopInput(String name) {
        return "{\"placeId\": \"" + place(name) + "\", \"pickup\": true, \"dropoff\": true}";
    }

    private ResultActions ask(Person person, String name, boolean pickup) throws Exception {
        return as(person, post(ofPassenger()).content("{\"placeId\": \"" + place(name) + "\", \"pickup\": " + pickup + "}"));
    }

    private ResultActions ofTrip(Person person) throws Exception {
        return as(person, get(MINE + "/" + trip + "/place-requests"));
    }

    private ResultActions answer(Person person, String request, String answer) throws Exception {
        return as(person, post(MINE + "/" + trip + "/place-requests/" + request + "/" + answer));
    }

    private List<String> stops() {
        return jdbc.sql("SELECT label || ' ' || planned_at FROM cs_trip_stops WHERE trip_id = ?::uuid ORDER BY stop_no").param(trip).query(String.class).list();
    }
}
