package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;

/** The owner of a shared car sees who travels only after a release. */
class CarPassengerPrivacyTest extends CarBookingSteps {

    @Test
    void beforeTheReleaseThereAreOnlyNumbers() throws Exception {
        send(passenger, key(), input(4500, 1).replace("\"MALE\"", "null")).andExpect(status().isBadRequest());
        var id = paid(passenger, 1, 2);
        numbers().andExpect(jsonPath("$.passengers").value(2)).andExpect(jsonPath("$.men").value(2)).andExpect(jsonPath("$.women").value(0)).andExpect(jsonPath("$.seats").value(2))
                .andExpect(jsonPath("$.bookings").value(1)).andExpect(jsonPath("$.status").value("SCHEDULED")).andExpect(jsonPath("$.shown").value(false));
        as(passenger, get(MINE + "/" + trip + "/passenger-summary")).andExpect(status().isNotFound());
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(0)));
        // When people get on, the seats and booking numbers are enough.
        departs("30 minutes");
        as(owner, post(MINE + "/" + trip + "/bookings/" + id + "/board")).andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].fullName").doesNotExist())
                .andExpect(jsonPath("$[0].phone").doesNotExist()).andExpect(jsonPath("$[0].pickup").doesNotExist()).andExpect(jsonPath("$[0].presence").value("ON_BOARD"));
        assertThat(jdbc.sql("SELECT string_agg(n::text, ' ') FROM notifications n WHERE user_id = ?").param(owner.id()).query(String.class).single())
                .doesNotContain("Passenger 1", "77123450", jdbc.sql("SELECT min(reference) FROM cs_bookings WHERE trip_id = ?::uuid").param(trip).query(String.class).single());

        run();
        numbers().andExpect(jsonPath("$.status").value("AUTOMATICALLY_RELEASED")).andExpect(jsonPath("$.shown").value(true));
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").value("Passenger 1")).andExpect(jsonPath("$[0].phone").value("+94771234501"));
        assertThat(told(owner, "CAR_OWNER")).endsWith("PASSENGERS_RELEASED");
        as(admin, get("/api/v1/admin/passenger-releases/CAR_SHARING/trips").param("text", plate())).andExpect(status().isOk());
    }

    @Test
    void aSuspendedOwnerSeesNobody() throws Exception {
        paid(passenger, 1);
        release("CAR_SHARING", trip).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("MANUALLY_RELEASED"));
        decide("car-sharing/owners", companyId(owner), "{\"decision\": \"SUSPEND\", \"message\": \"Complaint\"}").andExpect(status().isOk());
        assertThat(as(owner, get(MINE + "/" + trip + "/passengers")).andReturn().getResponse().getContentAsString()).doesNotContain("Passenger 1", "77123450");
    }

    private String plate() {
        return jdbc.sql("SELECT reference FROM cs_trips WHERE id = ?::uuid").param(trip).query(String.class).single();
    }

    private void run() {
        context.getBean(org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor.class).getScheduledTasks().stream().filter(one -> one.toString().endsWith("releaseDue"))
                .findFirst().orElseThrow().getTask().getRunnable().run();
    }

    private org.springframework.test.web.servlet.ResultActions numbers() throws Exception {
        return as(owner, get(MINE + "/" + trip + "/passenger-summary")).andExpect(status().isOk());
    }
}
