package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.Collections;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** The day of a shared trip: tickets are checked, the car starts and arrives. */
class CarTripRunsTest extends CarBookingSteps {

    @Test
    void anOwnerChecksTicketsDrivesAndFinishes() throws Exception {
        var other = person("PASSENGER");
        var first = paid(passenger, 1, 2);
        var second = paid(other, 3);
        check(ticket(passenger, first)).andExpect(jsonPath("$.code").value("BOARDING_CLOSED"));
        run("start").andExpect(jsonPath("$.code").value("TOO_EARLY_TO_START"));

        departs("30 minutes");
        check(ticket(passenger, first)).andExpect(status().isOk()).andExpect(jsonPath("$[0].presence").value("ON_BOARD")).andExpect(jsonPath("$[1].presence").value("ON_BOARD"))
                .andExpect(jsonPath("$", hasSize(2)));
        check(ticket(passenger, first)).andExpect(jsonPath("$.code").value("TICKET_USED"));
        check("C1.nothing").andExpect(jsonPath("$.code").value("TICKET_WRONG"));
        run("start").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_PROGRESS")).andExpect(jsonPath("$.startedAt").exists());
        assertThat(SENT.get(passenger.phone())).contains("has started", "Colombo - Jaffna");
        run("start").andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        booking(other, second).andExpect(jsonPath("$.cancellation").doesNotExist()).andExpect(jsonPath("$.ownerPhone").exists());
        as(other, post(BOOKINGS + "/" + second + "/cancel").content("{\"refund\": 4500}")).andExpect(jsonPath("$.code").value("TOO_LATE_TO_CANCEL"));

        finish().andExpect(jsonPath("$.code").value("TOO_EARLY_TO_FINISH"));
        departs("-3 hours");
        finish(first).andExpect(jsonPath("$.code").value("PASSENGERS_CHANGED"));
        finish(java.util.UUID.randomUUID().toString()).andExpect(jsonPath("$.code").value("PASSENGERS_CHANGED"));
        finish(second).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("COMPLETED")).andExpect(jsonPath("$.completedAt").exists());
        assertThat(SENT.get(passenger.phone())).contains("is finished");
        assertThat(SENT.get(other.phone())).doesNotContain("is finished");
        booking(passenger, first).andExpect(jsonPath("$.status").value("COMPLETED")).andExpect(jsonPath("$.ownerPhone").doesNotExist());
        booking(other, second).andExpect(jsonPath("$.status").value("NO_SHOW"));
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(3))).andExpect(jsonPath("$[0].presence").value("TRAVELLED"))
                .andExpect(jsonPath("$[2].presence").value("ABSENT")).andExpect(jsonPath("$[0].phone").doesNotExist());
        // Whoever did not come has paid all the same.
        as(owner, get("/api/v1/car-sharing/owner/earnings")).andExpect(jsonPath("$.earned").value(12150.0)).andExpect(jsonPath("$.coming").value(0));
    }

    @Test
    void anOwnerCanLetAPassengerOnByName() throws Exception {
        var id = paid(passenger, 1);
        departs("30 minutes");
        board(owner, id).andExpect(status().isOk()).andExpect(jsonPath("$[0].presence").value("ON_BOARD"));
        board(owner, id).andExpect(jsonPath("$.code").value("TICKET_USED"));
        as(passenger, delete(MINE + "/" + trip + "/bookings/" + id + "/board")).andExpect(status().isNotFound());
        as(owner, delete(MINE + "/" + trip + "/bookings/" + id + "/board")).andExpect(status().isOk()).andExpect(jsonPath("$[0].presence").value("EXPECTED"));
        board(owner, id).andExpect(status().isOk());
        board(owner, held(person("PASSENGER"), 2)).andExpect(jsonPath("$.code").value("TICKET_CANCELLED"));
    }

    @Test
    void onlyTheOwnerRunsTheTrip() throws Exception {
        var id = paid(passenger, 1);
        departs("30 minutes");
        for (var action : new String[] {"start", "complete"}) {
            as(passenger, post(MINE + "/" + trip + "/" + action).content("{\"absent\": []}")).andExpect(status().isNotFound());
            mvc.perform(post(MINE + "/" + trip + "/" + action)).andExpect(status().isUnauthorized());
        }
        board(passenger, id).andExpect(status().isNotFound());
    }

    @Test
    void aTripWithoutPassengersDoesNotStart() throws Exception {
        held(passenger, 1);
        departs("30 minutes");
        run("start").andExpect(jsonPath("$.code").value("TRIP_HAS_NO_PASSENGERS"));
    }

    @Test
    void whoeverIsStillPayingWhenTheCarLeavesGetsTheMoneyBack() throws Exception {
        paid(passenger, 1);
        var late = person("PASSENGER");
        var id = held(late, 2);
        var payment = pay(late, id);
        departs("30 minutes");
        run("start").andExpect(status().isOk());
        booking(late, id).andExpect(jsonPath("$.status").value("CANCELLED"));
        finish(late, payment, true);
        booking(late, id).andExpect(jsonPath("$.status").value("CANCELLED"));
        as(late, get(BOOKINGS + "/" + id + "/refunds")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].amount").value(4500.0));
    }

    @Test
    void tenChecksAtOnceLetOneTicketIn() throws Exception {
        var code = ticket(passenger, paid(passenger, 1));
        departs("30 minutes");
        Callable<Integer> check = () -> check(code).andReturn().getResponse().getStatus();
        try (var pool = Executors.newFixedThreadPool(10)) {
            var ok = 0;
            for (var answer : pool.invokeAll(Collections.nCopies(10, check))) {
                ok += answer.get() == 200 ? 1 : 0;
            }
            assertThat(ok).isEqualTo(1);
        }
    }

    @Test
    void theDatabaseKeepsTheOrderOfThings() throws Exception {
        var id = paid(passenger, 1);
        departs("-1 hour");
        refused("UPDATE cs_trips SET status = 'IN_PROGRESS' WHERE id = ?::uuid", trip, "cs_trip_times_follow_status");
        run("start").andExpect(status().isOk());
        refused("UPDATE cs_trips SET status = 'COMPLETED', completed_at = now() WHERE id = ?::uuid", trip, "still open");
        board(owner, id).andExpect(status().isOk());
        finish().andExpect(status().isOk());
        refused("UPDATE cs_tickets SET status = 'ISSUED', boarded_at = NULL WHERE booking_id = ?::uuid", id, "not valid for a trip now");
    }

    // ---- steps

    private void refused(String change, String id, String why) {
        assertThatThrownBy(() -> jdbc.sql(change).param(id).update()).hasMessageContaining(why);
    }

    /** Moves the trip, as if time had passed. */
    private void departs(String in) {
        jdbc.sql("ALTER TABLE cs_trips DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE cs_trips SET departs_at = now() + ?::interval, arrives_at = now() + ?::interval + interval '8 hours' WHERE id = ?::uuid").params(in, in, trip).update();
        jdbc.sql("ALTER TABLE cs_trips ENABLE TRIGGER USER").update();
    }

    private String paid(Person person, int... seats) throws Exception {
        var id = held(person, seats);
        finish(person, pay(person, id), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        return id;
    }

    private String ticket(Person person, String booking) throws Exception {
        return JsonPath.read(booking(person, booking).andReturn().getResponse().getContentAsString(), "$.ticket.qr");
    }

    private ResultActions run(String action) throws Exception {
        return as(owner, post(MINE + "/" + trip + "/" + action));
    }

    private ResultActions finish(String... absent) throws Exception {
        return as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": [%s]}".formatted(absent.length == 0 ? "" : '"' + String.join("\", \"", absent) + '"')));
    }

    private ResultActions check(String code) throws Exception {
        return as(owner, post(MINE + "/" + trip + "/tickets").content("{\"code\": \"%s\"}".formatted(code)));
    }

    private ResultActions board(Person person, String booking) throws Exception {
        return as(person, post(MINE + "/" + trip + "/bookings/" + booking + "/board"));
    }
}
