package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.ResultMatcher;

/** Passengers move their own seats to another date, or hold the ticket and use its token later. */
class TicketChangesTest extends TravelSteps {

    private static final Instant FIRST = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(5, ChronoUnit.DAYS);
    private static final Instant SECOND = FIRST.plus(7, ChronoUnit.DAYS);

    private Person priya;
    private Person jana;

    @BeforeEach
    void twoPassengers() {
        priya = person("PASSENGER");
        jana = person("PASSENGER");
    }

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    // ---- moving seats

    @Test
    void seatsMoveToAnotherDateAndVanAtTheSamePrice() throws Exception {
        var trip = trip(owner, FIRST, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3, 4);
        var other = trip(jana, SECOND, 4800, false, "Colombo", "Jaffna");
        var wrongWay = trip(person("PASSENGER"), SECOND, 4800, true, "Jaffna", "Colombo");
        booking(id).andExpect(jsonPath("$.options.move").value(true)).andExpect(jsonPath("$.options.hold").value(true)).andExpect(jsonPath("$.options.tokenMonths").value(6));
        as(priya, get("/api/v1/bookings/" + id + "/change/trips?date=" + SECOND.atZone(ZONE).toLocalDate())).andExpect(jsonPath("$.value").value(9600.0)).andExpect(listed(other, 1)).andExpect(listed(wrongWay, 0))
                .andExpect(listed(trip, 0)).andExpect(jsonPath("$.trips[?(@.tripId == '%s')].toPay".formatted(other), contains(0.0)));
        as(priya, get("/api/v1/bookings/" + id + "/change/trips?date=" + FIRST.atZone(ZONE).toLocalDate())).andExpect(listed(other, 0));
        as(jana, get("/api/v1/bookings/" + id + "/change/trips")).andExpect(status().isNotFound());

        move(jana, id, other, 9600).andExpect(status().isNotFound());
        move(priya, id, other, 9000).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        move(priya, id, trip, 9600).andExpect(jsonPath("$.code").value("OTHER_ROUTE"));
        var oldTickets = tickets(priya, id);
        var moved = move(priya, id, other, 9600).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.passengers", hasSize(2)))
                .andExpect(jsonPath("$.replaces.id").value(id)).andExpect(jsonPath("$.credit").value(9600.0)).andExpect(jsonPath("$.due").doesNotExist());
        String next = read(moved, "$.id");

        booking(id).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.replacedBy.id").value(next)).andExpect(jsonPath("$.options").doesNotExist());
        assertThat(booked(trip)).isZero();
        assertThat(booked(other)).isEqualTo(2);
        assertThat(tickets(priya, id)).isEmpty();
        assertThat(tickets(priya, next)).hasSize(2).doesNotContainAnyElementsOf(oldTickets);
        assertThat(money(id)).isZero();
        assertThat(money(next)).isEqualTo(9600);
        refunds(next).andExpect(jsonPath("$", hasSize(0)));
        assertThat(prepaid(id, next)).isZero();
        move(priya, id, other, 9600).andExpect(jsonPath("$.code").value("BOOKING_STATUS_WRONG"));
    }

    @Test
    void theDifferenceToACheaperTripGoesBack() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        var other = trip(jana, SECOND, 4000, true, "Colombo", "Jaffna");
        // Four days before, 100% comes back. A day and a half before it is 70%, and it stays 70% after moving.
        leavesIn(id, 36 * 60);
        as(priya, get("/api/v1/bookings/" + id + "/change/trips?date=" + SECOND.atZone(ZONE).toLocalDate())).andExpect(jsonPath("$.trips[?(@.tripId == '%s')].back".formatted(other), contains(800.0)));
        String next = read(move(priya, id, other, 4000).andExpect(status().isOk()), "$.id");
        refunds(next).andExpect(jsonPath("$[0].amount").value(800.0)).andExpect(jsonPath("$[0].reason").value("PRICE_DIFFERENCE"));
        refunds(id).andExpect(jsonPath("$", hasSize(0)));

        booking(next).andExpect(jsonPath("$.cancellation.percent").value(70)).andExpect(jsonPath("$.cancellation.refund").value(2800.0)).andExpect(jsonPath("$.refundSteps", hasSize(2)));
        as(priya, post("/api/v1/bookings/" + next + "/cancel").content("{\"refund\": 2800}")).andExpect(status().isOk());
        refunds(next).andExpect(jsonPath("$", hasSize(2)));
        assertThat(paymentOf(id)).isEqualTo("REFUND_PENDING");
        run("Refunds.send");
        assertThat(paymentOf(id)).isEqualTo("PARTIALLY_REFUNDED");
        assertThat(money(next)).isEqualTo(1200);
        assertThat(prepaid(id, next)).isZero();
    }

    @Test
    void aDearerTripWaitsUntilTheRestIsPaid() throws Exception {
        var trip = trip(owner, FIRST, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3);
        var other = trip(jana, SECOND, 5500, true, "Colombo", "Jaffna");
        String next = read(move(priya, id, other, 5500).andExpect(jsonPath("$.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.due").value(700.0))
                .andExpect(jsonPath("$.cashPossible").value(false)).andExpect(jsonPath("$.credit").value(4800.0)), "$.id");
        booking(id).andExpect(jsonPath("$.status").value("CONFIRMED"));
        assertThat(booked(trip)).isOne();

        pay(priya, next);
        booking(id).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.replacedBy.id").value(next));
        booking(next).andExpect(jsonPath("$.status").value("CONFIRMED"));
        assertThat(booked(trip)).isZero();
        assertThat(prepaid(id, next)).isZero();

        // Both payments go back, the newest first.
        as(priya, post("/api/v1/bookings/" + next + "/cancel").content("{\"refund\": 5500}")).andExpect(status().isOk());
        refunds(next).andExpect(jsonPath("$[*].amount", org.hamcrest.Matchers.containsInAnyOrder(700.0, 4800.0)));
        run("Refunds.send");
        assertThat(paymentOf(id)).isEqualTo("REFUNDED");
        assertThat(paymentOf(next)).isEqualTo("REFUNDED");
    }

    @Test
    void whoDoesNotPayTheRestKeepsTheOldSeats() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        var other = trip(jana, SECOND, 5500, true, "Colombo", "Jaffna");
        String first = read(move(priya, id, other, 5500), "$.id");
        // Asking again lets the first seat go.
        String second = read(move(priya, id, other, 5500).andExpect(status().isOk()), "$.id");
        booking(first).andExpect(jsonPath("$.status").value("CANCELLED"));
        jdbc.sql("UPDATE seat_holds SET expires_at = now() - interval '1 minute', created_at = now() - interval '20 minutes' WHERE booking_id = ?::uuid").param(second).update();
        run(".bookings.Bookings.expire");
        booking(second).andExpect(jsonPath("$.status").value("EXPIRED"));
        booking(id).andExpect(jsonPath("$.status").value("CONFIRMED"));
        assertThat(money(id)).isEqualTo(4800);
    }

    @Test
    void thePaymentComesBackWhenTheOldBookingHasEnded() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        var other = trip(jana, SECOND, 5500, true, "Colombo", "Jaffna");
        String next = read(move(priya, id, other, 5500), "$.id");
        var payment = read(as(priya, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}".formatted(next))), "$.id");
        as(priya, post("/api/v1/bookings/" + id + "/cancel").content("{\"refund\": 4800}")).andExpect(status().isOk());
        as(priya, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        refunds(next).andExpect(jsonPath("$[0].reason").value("PAID_TOO_LATE")).andExpect(jsonPath("$[0].amount").value(700.0));
        booking(next).andExpect(jsonPath("$.status").value("PENDING_PAYMENT"));
        assertThat(booked(other)).isZero();
    }

    @Test
    void movingAndHoldingEndThreeHoursBefore() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        var other = trip(jana, SECOND, 4800, true, "Colombo", "Jaffna");
        leavesIn(id, 179);
        booking(id).andExpect(jsonPath("$.options.move").value(false)).andExpect(jsonPath("$.options.hold").value(false)).andExpect(jsonPath("$.options.holdUntil").exists());
        move(priya, id, other, 4800).andExpect(jsonPath("$.code").value("MOVE_TOO_LATE"));
        hold(priya, id).andExpect(jsonPath("$.code").value("HOLD_TOO_LATE"));
        leavesIn(id, 181);
        setting("false", "false").andExpect(status().is2xxSuccessful());
        move(priya, id, other, 4800).andExpect(jsonPath("$.code").value("MOVE_OFF"));
        hold(priya, id).andExpect(jsonPath("$.code").value("HOLD_OFF"));
        setting("true", "true").andExpect(status().is2xxSuccessful());
        hold(priya, id).andExpect(status().isOk());
    }

    @Test
    void seatsForWomenStayForWomen() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        var other = trip(jana, SECOND, 4800, true, "Colombo", "Jaffna");
        jdbc.sql("UPDATE trip_seats SET ladies_designated = true WHERE trip_id = ?::uuid").param(other).update();
        as(priya, get("/api/v1/bookings/" + id + "/change/trips")).andExpect(listed(other, 0));
        move(priya, id, other, 4800).andExpect(jsonPath("$.code").value("NOT_ENOUGH_SEATS"));
    }

    // ---- holding a ticket

    @Test
    void aHeldTicketIsUsedOnceOnAnotherDate() throws Exception {
        var trip = trip(owner, FIRST, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, true, 3, 4);
        var held = hold(priya, id).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("HELD")).andExpect(jsonPath("$.value").value(9600.0)).andExpect(jsonPath("$.seats").value(2));
        String token = read(held, "$.token");
        assertThat(token).matches("RH-[2-9A-Z]{4}-[2-9A-Z]{4}");
        assertThat(Instant.parse(read(held, "$.validUntil"))).isAfter(Instant.now().plus(179, ChronoUnit.DAYS)).isBefore(Instant.now().plus(185, ChronoUnit.DAYS));
        hold(priya, id).andExpect(jsonPath("$.token").value(token));
        assertThat(booked(trip)).isZero();
        assertThat(tickets(priya, id)).isEmpty();
        assertThat(SENT.get(priya.phone())).contains(token, "9,600");
        booking(id).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.ticketHold.token").value(token));
        refunds(id).andExpect(jsonPath("$", hasSize(0)));
        // The money waits. The company of the first trip cannot be paid for it.
        assertThat(state(id)).isEqualTo("TRIP_NOT_FINISHED");

        var other = trip(jana, SECOND, 4000, true, "Colombo", "Jaffna");
        use(jana, token, other, 8000).andExpect(status().isNotFound());
        as(jana, get("/api/v1/ticket-holds/" + token + "/trips")).andExpect(status().isNotFound());
        as(priya, get("/api/v1/ticket-holds/" + token + "/trips?date=" + SECOND.atZone(ZONE).toLocalDate())).andExpect(jsonPath("$.trips[?(@.tripId == '%s')].back".formatted(other), contains(1600.0)));
        String next = read(use(priya, token, other, 8000).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CONFIRMED")), "$.id");
        use(priya, token, other, 8000).andExpect(jsonPath("$.code").value("TOKEN_USED"));
        as(priya, get("/api/v1/ticket-holds")).andExpect(jsonPath("$[0].status").value("USED")).andExpect(jsonPath("$[0].usedFor.id").value(next));
        refunds(next).andExpect(jsonPath("$[0].amount").value(1600.0));
        assertThat(money(id)).isZero();
        assertThat(money(next)).isEqualTo(8000);
        assertThat(prepaid(id, next)).isZero();
    }

    @Test
    void tenUsesAtOnceMakeOneBooking() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        String token = read(hold(priya, id), "$.token");
        var other = trip(jana, SECOND, 4800, true, "Colombo", "Jaffna");
        var answers = together(Collections.nCopies(10, () -> use(priya, token, other, 4800).andReturn().getResponse().getStatus()));
        assertThat(answers).containsOnly(200, 409).containsOnlyOnce(200);
        assertThat(booked(other)).isOne();
    }

    @Test
    void anOldTokenIsNotValidAnyMore() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        String token = read(hold(priya, id), "$.token");
        jdbc.sql("ALTER TABLE ticket_holds DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE ticket_holds SET created_at = now() - interval '7 months', valid_until = now() - interval '1 month' WHERE token = ?").param(token).update();
        jdbc.sql("ALTER TABLE ticket_holds ENABLE TRIGGER USER").update();
        use(priya, token, trip(jana, SECOND, 4800, true, "Colombo", "Jaffna"), 4800).andExpect(jsonPath("$.code").value("TOKEN_EXPIRED"));
        as(priya, get("/api/v1/ticket-holds")).andExpect(jsonPath("$[0].status").value("EXPIRED"));
    }

    // ---- what comes after the trip

    @Test
    void theNewCompanyIsPaidFromTheFirstPayment() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        String next = read(move(priya, id, trip(jana, SECOND, 4800, true, "Colombo", "Jaffna"), 4800), "$.id");
        drive(next);
        assertThat(state(next)).isEqualTo("MONEY_ON_THE_WAY");
        jdbc.sql("""
                WITH d AS (INSERT INTO gateway_deposits (provider, provider_reference, received_on, gross_amount, fee_amount, net_amount)
                  SELECT 'sandbox', gen_random_uuid()::text, current_date, 4800, 0, 4800 RETURNING id)
                UPDATE payments SET gateway_deposit_id = (SELECT id FROM d), gateway_fee = 0 WHERE booking_id = ?::uuid
                """).param(id).update();
        assertThat(state(next)).isEqualTo("READY");
    }

    @Test
    void theDatabaseKeepsTheRecords() throws Exception {
        var id = paid(priya, trip(owner, FIRST, 4800, true, "Colombo", "Jaffna"), false, 3);
        String token = read(hold(priya, id), "$.token");
        read(use(priya, token, trip(jana, SECOND, 4800, true, "Colombo", "Jaffna"), 4800), "$.id");
        for (var sql : List.of(
                "UPDATE ticket_holds SET status = 'HELD', ended_at = NULL WHERE booking_id = ?::uuid", "DELETE FROM ticket_holds WHERE booking_id = ?::uuid",
                "UPDATE booking_changes SET credit = 1 WHERE from_booking_id = ?::uuid", "DELETE FROM booking_changes WHERE from_booking_id = ?::uuid",
                "UPDATE bookings SET refund_cap = 1 WHERE id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(sql).param(id).update()).as(sql).isInstanceOf(DataAccessException.class);
        }
    }

    // ----

    private static ResultMatcher listed(String trip, int times) {
        return jsonPath("$.trips[?(@.tripId == '%s')]".formatted(trip), hasSize(times));
    }

    private ResultActions booking(String id) throws Exception {
        return as(priya, get("/api/v1/bookings/" + id)).andExpect(status().isOk());
    }

    private ResultActions move(Person person, String id, String trip, int price) throws Exception {
        return as(person, post("/api/v1/bookings/" + id + "/change").content("{\"tripId\": \"%s\", \"price\": %d}".formatted(trip, price)));
    }

    private ResultActions hold(Person person, String id) throws Exception {
        return as(person, post("/api/v1/bookings/" + id + "/hold"));
    }

    private ResultActions use(Person person, String token, String trip, int price) throws Exception {
        return as(person, post("/api/v1/ticket-holds/" + token + "/use").content("{\"tripId\": \"%s\", \"price\": %d}".formatted(trip, price)));
    }

    private ResultActions refunds(String id) throws Exception {
        return as(priya, get("/api/v1/bookings/" + id + "/refunds")).andExpect(status().isOk());
    }

    private ResultActions setting(String move, String hold) throws Exception {
        return as(admin, post("/api/v1/admin/business-rules").content("""
                {"scope": "EVERYONE", "startsOn": "%s", "changes": [{"key": "PASSENGER_CHANGES", "value":
                  {"moveAllowed": %s, "moveUntilHours": 3, "holdAllowed": %s, "holdUntilHours": 3, "tokenMonths": 6}}]}
                """.formatted(Instant.now().atZone(ZONE).toLocalDate(), move, hold)));
    }

    /** What the passenger has paid for this booking, as the money records say. */
    private int money(String id) {
        return jdbc.sql("SELECT coalesce(sum(customer_amount), 0)::int FROM commissions WHERE booking_id = ?::uuid").param(id).query(Integer.class).single();
    }

    /** Money of passengers that belongs to nobody yet. */
    private int prepaid(String... ids) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE account = 'CUSTOMER_PREPAYMENT' AND booking_id::text IN (:ids)").param("ids", List.of(ids))
                .query(Integer.class).single();
    }

    private String paymentOf(String id) {
        return jdbc.sql("SELECT status FROM payments WHERE booking_id = ?::uuid").param(id).query(String.class).single();
    }

    private String state(String id) {
        return jdbc.sql("SELECT earning_state(?::uuid, 0, now())").param(id).query(String.class).single();
    }
}
