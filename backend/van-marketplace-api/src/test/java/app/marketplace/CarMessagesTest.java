package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** The passenger and the owner find each other. */
class CarMessagesTest extends CarBookingSteps {

    @Test
    void thePassengerAndTheOwnerWriteToEachOther() throws Exception {
        var booking = paid(passenger, 1, 2);
        read(passenger, booking).andExpect(status().isOk()).andExpect(jsonPath("$.open").value(true)).andExpect(jsonPath("$.phone").exists()).andExpect(jsonPath("$.messages", hasSize(0)));
        write(passenger, booking, " We are at the bus stop. ").andExpect(status().isCreated()).andExpect(jsonPath("$.messages[0].text").value("We are at the bus stop."))
                .andExpect(jsonPath("$.messages[0].mine").value(true));
        assertThat(told(owner, "CAR_OWNER")).endsWith("CAR_MESSAGE_OWNER");
        read(owner, booking).andExpect(jsonPath("$.name").doesNotExist()).andExpect(jsonPath("$.phone").doesNotExist()).andExpect(jsonPath("$.messages", hasSize(1)));
        release("CAR_SHARING", trip).andExpect(status().isOk());
        write(owner, booking, "Two minutes.").andExpect(status().isCreated()).andExpect(jsonPath("$.name").value("Passenger 1")).andExpect(jsonPath("$.phone").value("+94771234501"))
                .andExpect(jsonPath("$.messages[0].mine").value(false)).andExpect(jsonPath("$.messages[1].mine").value(true));
        assertThat(told(passenger, "PASSENGER")).endsWith("CAR_MESSAGE");
        write(passenger, booking, " ").andExpect(status().isBadRequest());
        write(passenger, booking, "x".repeat(501)).andExpect(status().isBadRequest());
    }

    @Test
    void nobodyElseReadsOrWrites() throws Exception {
        var booking = paid(passenger, 1);
        for (var stranger : List.of(person("PASSENGER"), admin)) {
            read(stranger, booking).andExpect(status().isNotFound());
            write(stranger, booking, "Hello").andExpect(status().isNotFound());
        }
        mvc.perform(get(path(booking))).andExpect(status().isUnauthorized());
        // Before the payment there is nobody to write to.
        var held = held(person("PASSENGER"), 2);
        read(owner, held).andExpect(status().isNotFound());
    }

    @Test
    void itEndsWithTheTrip() throws Exception {
        var booking = paid(passenger, 1);
        write(passenger, booking, "See you").andExpect(status().isCreated());
        departs("-9 hours");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        write(owner, booking, "On my way").andExpect(status().isCreated());
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": []}")).andExpect(status().isOk());
        read(passenger, booking).andExpect(jsonPath("$.open").value(false)).andExpect(jsonPath("$.phone").doesNotExist()).andExpect(jsonPath("$.messages", hasSize(2)));
        write(passenger, booking, "Thank you").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("MESSAGES_CLOSED"));
        assertThatThrownBy(() -> insert(booking)).isInstanceOf(DataAccessException.class);
    }

    @Test
    void itEndsWhenOneBlocksTheOtherOrTheSeatsAreGivenBack() throws Exception {
        var booking = paid(passenger, 1);
        as(owner, post(BOOKINGS + "/" + booking + "/block")).andExpect(status().is2xxSuccessful());
        write(passenger, booking, "Hello?").andExpect(jsonPath("$.code").value("MESSAGES_CLOSED"));
        assertThatThrownBy(() -> insert(booking)).isInstanceOf(DataAccessException.class);
        // They still travel together, so they can call.
        read(passenger, booking).andExpect(jsonPath("$.open").value(false)).andExpect(jsonPath("$.phone").exists());

        var other = person("PASSENGER");
        var cancelled = paid(other, 2);
        as(other, post(BOOKINGS + "/" + cancelled + "/cancel").content("{\"refund\": 4500}")).andExpect(status().isOk());
        read(other, cancelled).andExpect(jsonPath("$.open").value(false)).andExpect(jsonPath("$.phone").doesNotExist());
        write(other, cancelled, "Hello").andExpect(status().isConflict());
    }

    @Test
    void whatWasWrittenStays() throws Exception {
        var booking = paid(passenger, 1);
        write(passenger, booking, "Hello").andExpect(status().isCreated());
        for (var change : List.of("UPDATE cs_messages SET text = 'x' WHERE booking_id = ?::uuid", "DELETE FROM cs_messages WHERE booking_id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(booking).update()).as(change).isInstanceOf(DataAccessException.class);
        }
    }

    // ---- steps

    private static String path(String booking) {
        return BOOKINGS + "/" + booking + "/messages";
    }

    private ResultActions read(Person person, String booking) throws Exception {
        return as(person, get(path(booking)));
    }

    private ResultActions write(Person person, String booking, String text) throws Exception {
        return as(person, post(path(booking)).content("{\"text\": \"%s\"}".formatted(text)));
    }

    private void insert(String booking) {
        jdbc.sql("INSERT INTO cs_messages (booking_id, sender_id, text) VALUES (?::uuid, ?, 'Hello')").params(booking, passenger.id()).update();
    }
}
