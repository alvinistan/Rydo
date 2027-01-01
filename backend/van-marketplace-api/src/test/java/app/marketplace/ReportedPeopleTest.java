package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** After reports about people in shared cars the team warns them, and stops passengers from booking. */
class ReportedPeopleTest extends CarBookingSteps {

    private static final String PEOPLE = "/api/v1/admin/car-sharing/reported-people";

    private String booking;

    @BeforeEach
    void aPaidSeat() throws Exception {
        booking = paid(passenger, 1);
    }

    @Test
    void theListCountsTheReportsAboutEachPerson() throws Exception {
        report(passenger, "MORE_MONEY");
        report(passenger, "RUDE");
        report(owner, "OTHER");
        list(owner, "CAR_OWNER").andExpect(jsonPath(at(owner) + ".reports").value(2)).andExpect(jsonPath(at(owner) + ".waiting").value(2))
                .andExpect(jsonPath(at(owner) + ".topics[*]").value(org.hamcrest.Matchers.containsInAnyOrder("RUDE", "MORE_MONEY")))
                .andExpect(jsonPath(at(owner) + ".carOwnerId").isNotEmpty()).andExpect(jsonPath(at(owner) + ".blocked").value(false));
        list(passenger, "PASSENGER").andExpect(jsonPath(at(passenger) + ".reports").value(1)).andExpect(jsonPath(at(passenger) + ".carOwnerId").isEmpty());
        for (var other : new Person[] {owner, passenger}) {
            as(other, get(PEOPLE)).andExpect(status().isForbidden());
            warn(other, passenger, "PASSENGER").andExpect(status().isForbidden());
            block(other, passenger).andExpect(status().isForbidden());
        }
    }

    @Test
    void aWarningReachesThePersonAndStays() throws Exception {
        report(passenger, "MORE_MONEY");
        warn(admin, owner, "CAR_OWNER").andExpect(status().isNoContent());
        list(owner, "CAR_OWNER").andExpect(jsonPath(at(owner) + ".warnings").value(1));
        assertThat(told(owner, "CAR_OWNER")).endsWith("CAR_PERSON_WARNED");
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'WARN' AND entity_id = ?").param(owner.id()).query(Integer.class).single()).isOne();
        // Nobody reported them in that role.
        warn(admin, owner, "PASSENGER").andExpect(jsonPath("$.code").value("NOT_REPORTED"));
        warn(admin, passenger, "PASSENGER").andExpect(jsonPath("$.code").value("NOT_REPORTED"));
        warn(admin, owner, "DRIVER").andExpect(jsonPath("$.code").value("NOT_REPORTED"));
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM cs_warnings WHERE user_id = ?").param(owner.id()).update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void aBlockedPassengerKeepsPaidSeatsAndBooksNothingNew() throws Exception {
        block(admin, passenger).andExpect(jsonPath("$.code").value("NOT_REPORTED"));
        report(owner, "RUDE");
        block(admin, passenger).andExpect(status().isNoContent());
        block(admin, passenger).andExpect(status().isNoContent());
        list(passenger, "PASSENGER").andExpect(jsonPath(at(passenger) + ".blocked").value(true)).andExpect(jsonPath(at(passenger) + ".blockedReason").value("Rude twice"));
        assertThat(told(passenger, "PASSENGER").stream().filter("CAR_PERSON_BARRED"::equals)).hasSize(1);

        book(passenger, key(), 2).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("CAR_SHARING_BARRED"));
        as(passenger, post("/api/v1/car-sharing/trips/" + trip + "/offers").content("{\"seats\": 1, \"seatPrice\": 4000}")).andExpect(jsonPath("$.code").value("CAR_SHARING_BARRED"));
        booking(passenger, booking).andExpect(jsonPath("$.status").value("CONFIRMED"));
        book(person("PASSENGER"), key(), 2).andExpect(status().isCreated());

        as(admin, post(PEOPLE + "/" + passenger.id() + "/unblock")).andExpect(status().isNoContent());
        assertThat(told(passenger, "PASSENGER")).endsWith("CAR_PERSON_ALLOWED");
        book(passenger, key(), 3).andExpect(status().isCreated());
    }

    // ---- steps

    private void report(Person who, String topic) throws Exception {
        as(who, post("/api/v1/help").content("{\"topic\": \"%s\", \"carBookingId\": \"%s\", \"text\": \"Not good\"}".formatted(topic, booking))).andExpect(status().isCreated());
    }

    private static String at(Person person) {
        return "$[?(@.userId == '" + person.id() + "')]";
    }

    private ResultActions list(Person person, String role) throws Exception {
        return as(admin, get(PEOPLE)).andExpect(status().isOk()).andExpect(jsonPath(at(person) + ".role").value(role));
    }

    private ResultActions warn(Person by, Person person, String role) throws Exception {
        return as(by, post(PEOPLE + "/" + person.id() + "/warning").content("{\"role\": \"%s\", \"text\": \"Please ask only for the agreed price\"}".formatted(role)));
    }

    private ResultActions block(Person by, Person person) throws Exception {
        return as(by, post(PEOPLE + "/" + person.id() + "/block").content("{\"reason\": \"Rude twice\"}"));
    }
}
