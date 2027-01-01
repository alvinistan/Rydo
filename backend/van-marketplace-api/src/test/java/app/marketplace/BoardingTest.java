package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The driver checks tickets at the door of the van. */
class BoardingTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    private Person priya;
    private String trip;
    private String id;

    @BeforeEach
    void aPaidBooking() throws Exception {
        priya = person("PASSENGER");
        trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        id = paid(priya, trip, false, 3, 4);
    }

    /** Scenario 14 of the brief. */
    @Test
    void aTicketBoardsOnce() throws Exception {
        var ticket = tickets(priya, id).getFirst();
        board(ticket).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        start();
        var driver = driverOf(trip);
        var answers = TravelSteps.<String>together(Collections.nCopies(10, () -> read(as(driver, scan(ticket, "SCAN")).andExpect(status().isOk()), "$.result")));
        assertThat(answers).containsOnlyOnce("BOARDED").filteredOn("ALREADY_BOARDED"::equals).hasSize(9);
        board(ticket).andExpect(jsonPath("$.result").value("ALREADY_BOARDED")).andExpect(jsonPath("$.seat.boardedAt").isNotEmpty()).andExpect(jsonPath("$.seat.seat").isNotEmpty())
                .andExpect(jsonPath("$.boarding.seats[?(@.boardedAt)]", hasSize(1)));
        assertThat(scans("ALREADY_BOARDED")).isEqualTo(10);
        as(priya, get("/api/v1/bookings/" + id + "/tickets")).andExpect(jsonPath("$[0].status").value("BOARDED")).andExpect(jsonPath("$[1].status").value("ISSUED"));
        as(owner, get("/api/v1/trips/" + trip + "/boarding")).andExpect(jsonPath("$.seats[?(@.boardedAt)]", hasSize(1)));
        for (var change : List.of("UPDATE ticket_scans SET result = 'UNKNOWN'", "DELETE FROM ticket_scans", "UPDATE tickets SET boarded_at = now() WHERE status = 'BOARDED'",
                "UPDATE tickets SET token_hash = 'x' WHERE status = 'BOARDED'")) {
            assertThatThrownBy(() -> jdbc.sql(change).update()).as(change).isInstanceOf(DataAccessException.class);
        }
    }

    @Test
    void wrongTicketsStayOutside() throws Exception {
        var other = secondTrip(owner, LATER.plusSeconds(90_000), 4800);
        var elsewhere = paid(priya, other, false, 3);
        var cancelled = paid(priya, trip, false, 6);
        var old = tickets(priya, cancelled).getFirst();
        as(priya, post("/api/v1/bookings/" + cancelled + "/cancel").content("{\"refund\": 4800}")).andExpect(status().isOk());
        start();
        board("T1.nonsense").andExpect(jsonPath("$.result").value("UNKNOWN")).andExpect(jsonPath("$.seat").doesNotExist());
        board(old).andExpect(jsonPath("$.result").value("CANCELLED"));
        board(tickets(priya, elsewhere).getFirst()).andExpect(jsonPath("$.result").value("WRONG_TRIP")).andExpect(jsonPath("$.seat").doesNotExist());
        assertThat(scans("UNKNOWN") + scans("CANCELLED") + scans("WRONG_TRIP")).isEqualTo(3);
        var good = tickets(priya, id).getFirst();
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        for (var person : List.of(priya, stranger, driverOf(other))) {
            as(person, scan(good, "SCAN")).andExpect(status().is4xxClientError());
            as(person, get("/api/v1/driver/trips/" + trip + "/boarding")).andExpect(status().is4xxClientError());
        }
        as(stranger, get("/api/v1/trips/" + trip + "/boarding")).andExpect(status().isNotFound());
        assertThat(aboard()).isZero();
    }

    @Test
    void aNumberOrATapWorksTooAndCanBeTakenBack() throws Exception {
        start();
        var number = jdbc.sql("SELECT reference FROM tickets WHERE booking_id = ?::uuid ORDER BY seat_no LIMIT 1").param(id).query(String.class).single();
        as(driverOf(trip), scan(number.substring(3).toLowerCase(), "NUMBER")).andExpect(jsonPath("$.result").value("BOARDED")).andExpect(jsonPath("$.seat.ticket").value(number));
        for (var again = 0; again < 2; again++) {
            as(driverOf(trip), delete("/api/v1/driver/trips/" + trip + "/boarding/" + number)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.seats[?(@.boardedAt)]", hasSize(0)));
        }
        assertThat(scans("UNDONE")).isEqualTo(1);
        as(driverOf(trip), scan(number, "LIST")).andExpect(jsonPath("$.result").value("BOARDED"));
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/complete")).andExpect(status().isOk());
        as(driverOf(trip), delete("/api/v1/driver/trips/" + trip + "/boarding/" + number)).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        board(number).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        assertThat(aboard()).isEqualTo(1);
    }

    /** The letters after "TK-" are random, so they can begin with TK as well. */
    @Test
    void aNumberThatBeginsWithTkTwice() throws Exception {
        var number = "TK-TK" + UUID.randomUUID().toString().substring(0, 6).toUpperCase(Locale.ROOT);
        var old = jdbc.sql("SELECT id FROM tickets WHERE booking_id = ?::uuid ORDER BY seat_no LIMIT 1").param(id).query(UUID.class).single();
        jdbc.sql("UPDATE tickets SET status = 'CANCELLED' WHERE id = ?").param(old).update();
        jdbc.sql("INSERT INTO tickets (reference, booking_id, passenger_id, seat_no, token_hash) SELECT ?, booking_id, passenger_id, seat_no, ? FROM tickets WHERE id = ?")
                .params(number, number, old).update();
        start();
        as(driverOf(trip), scan(number.substring(3), "NUMBER")).andExpect(jsonPath("$.result").value("BOARDED")).andExpect(jsonPath("$.seat.ticket").value(number));
        for (var typed : List.of(number, number.replace("-", ""), number.toLowerCase(Locale.ROOT))) {
            as(driverOf(trip), scan(typed, "NUMBER")).andExpect(jsonPath("$.result").value("ALREADY_BOARDED"));
        }
    }

    /** Whoever paid and does not come gets nothing back, and the company earns the seat. */
    @Test
    void whoDoesNotCome() throws Exception {
        start();
        missed().andExpect(status().isOk()).andExpect(jsonPath("$.seats[?(@.missed == true)]", hasSize(2)));
        assertThat(state()).isEqualTo("NO_SHOW");
        // They come running after all.
        board(tickets(priya, id).getFirst()).andExpect(jsonPath("$.result").value("BOARDED")).andExpect(jsonPath("$.seat.missed").value(false));
        assertThat(state()).isEqualTo("CONFIRMED");
        missed().andExpect(jsonPath("$.code").value("ALREADY_ON_BOARD"));
        assertThatThrownBy(() -> jdbc.sql("UPDATE bookings SET status = 'NO_SHOW' WHERE id = ?::uuid").param(id).update()).hasMessageContaining("did come");
    }

    @Test
    void aPaidSeatThatStaysEmptyIsEarned() throws Exception {
        start();
        missed().andExpect(status().isOk());
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/complete")).andExpect(status().isOk());
        assertThat(state()).isEqualTo("NO_SHOW");
        assertThat(jdbc.sql("SELECT sum(provider_net)::int FROM commissions WHERE booking_id = ?::uuid").param(id).query(Integer.class).single()).isEqualTo(8640);
        assertThat(jdbc.sql("SELECT count(*) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.booking_id = ?::uuid").param(id).query(Integer.class).single()).isZero();
    }

    // ---- steps

    private void start() throws Exception {
        leavesIn(id, -1);
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
    }

    private MockHttpServletRequestBuilder scan(String ticket, String method) {
        return post("/api/v1/driver/trips/" + trip + "/boarding").content("{\"ticket\": \"%s\", \"method\": \"%s\"}".formatted(ticket, method));
    }

    private ResultActions board(String ticket) throws Exception {
        return as(driverOf(trip), scan(ticket, "SCAN"));
    }

    private ResultActions missed() throws Exception {
        return as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/missed").content("{\"booking\": \"%s\"}".formatted(reference())));
    }

    private String reference() {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private String state() {
        return jdbc.sql("SELECT status FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private int scans(String result) {
        return jdbc.sql("SELECT count(*) FROM ticket_scans WHERE trip_id = ?::uuid AND result = ?").params(trip, result).query(Integer.class).single();
    }

    private int aboard() {
        return jdbc.sql("SELECT count(*) FROM tickets t JOIN bookings b ON b.id = t.booking_id WHERE b.trip_id = ?::uuid AND t.status = 'BOARDED'").param(trip).query(Integer.class).single();
    }
}
