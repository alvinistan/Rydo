package app.marketplace;

import static org.hamcrest.Matchers.contains;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.security.SecretBox;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.ResultActions;

/** Cancelling after the payment, and what then happens with the money of the passenger, the company and the platform. */
class RefundsTest extends TravelSteps {

    private static final Instant SOON = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(10, ChronoUnit.HOURS);
    private static final Instant LATER = SOON.plus(5, ChronoUnit.DAYS);

    @Autowired
    SecretBox secrets;

    private Person priya;

    @BeforeEach
    void aPassenger() {
        priya = person("PASSENGER");
    }

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    // ---- the passenger cancels

    @Test
    void inTheFreeTimeEverythingComesBack() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3, 4);
        assertMoney(id, 9600, 960, 0, 8640);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation.refund").value(9600.0)).andExpect(jsonPath("$.cancellation.fee").value(0.0));

        cancel(priya, id, null).andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        cancel(priya, id, "4800").andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        cancel(person("PASSENGER"), id, "9600").andExpect(status().isNotFound());
        cancel(priya, id, "9600").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.cancellation").doesNotExist());
        cancel(priya, id, "9600").andExpect(jsonPath("$.code").value("BOOKING_STATUS_WRONG"));

        assertThat(booked(trip)).isZero();
        assertThat(tickets(priya, id)).isEmpty();
        assertMoney(id, 0, 0, 0, 0);
        refunds(priya, id).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].status").value("APPROVED")).andExpect(jsonPath("$[0].amount").value(9600.0));
        assertThat(payment(id)).isEqualTo("REFUND_PENDING");

        run("Refunds.send");
        refunds(priya, id).andExpect(jsonPath("$[0].status").value("SUCCEEDED")).andExpect(jsonPath("$[0].finishedAt").exists()).andExpect(jsonPath("$[0].test").value(true));
        refunds(person("PASSENGER"), id).andExpect(status().isNotFound());
        assertThat(payment(id)).isEqualTo("REFUNDED");
        assertThat(account(id, "PROVIDER_CLEARING")).isZero();
        assertThat(account(id, "CUSTOMER_PREPAYMENT")).isZero();
        paid(person("PASSENGER"), trip, false, 3);
    }

    @Test
    void inTheLastHoursHalfComesBackAndTheCommissionShrinks() throws Exception {
        var id = paid(priya, trip(owner, SOON, 4800, true, "Colombo", "Jaffna"), false, 3);
        cancel(priya, id, "2400").andExpect(status().isOk());
        assertMoney(id, 2400, 240, 0, 2160);
        run("Refunds.send");
        assertThat(payment(id)).isEqualTo("PARTIALLY_REFUNDED");
        assertThat(account(id, "PROVIDER_CLEARING")).isEqualTo(2400);
        assertThat(account(id, "OWNER_PAYABLE")).isEqualTo(-2160);
        assertThat(account(id, "PLATFORM_COMMISSION")).isEqualTo(-240);
    }

    @Test
    void theEarlierSomebodyCancelsTheMoreComesBack() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.refundSteps[*].hoursBefore", contains(72, 48, 12, 0))).andExpect(jsonPath("$.refundSteps[*].percent", contains(100, 80, 70, 50)));
        for (var step : List.of(new int[] {73, 4800}, new int[] {71, 3840}, new int[] {49, 3840}, new int[] {47, 3360}, new int[] {13, 3360}, new int[] {11, 2400}, new int[] {1, 2400})) {
            leavesIn(id, step[0] * 60);
            as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation.refund").value((double) step[1])).andExpect(jsonPath("$.cancellation.percent").value(step[1] / 48));
        }
        leavesIn(id, 49 * 60);
        cancel(priya, id, "3840").andExpect(status().isOk());
        assertMoney(id, 960, 96, 0, 864);
    }

    @Test
    void aBookingKeepsTheRuleItWasMadeUnder() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        // The start value from before the steps, which has ended.
        var old = jdbc.sql("SELECT id FROM business_rules WHERE rule_key = 'CANCELLATION' AND NOT jsonb_exists(value, 'steps')").query(UUID.class).single();
        jdbc.sql("ALTER TABLE bookings DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE bookings SET cancellation_rule_id = ? WHERE id = ?::uuid").params(old, id).update();
        jdbc.sql("ALTER TABLE bookings ENABLE TRIGGER USER").update();
        leavesIn(id, 25 * 60);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation.percent").value(100)).andExpect(jsonPath("$.refundSteps", hasSize(2)));
        leavesIn(id, 23 * 60);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation.refund").value(2400.0));
    }

    @Test
    void aTripThatHasLeftCannotBeCancelled() throws Exception {
        var trip = trip(owner, SOON, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3);
        leavesIn(id, -1);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation").doesNotExist());
        cancel(priya, id, "2400").andExpect(jsonPath("$.code").value("TOO_LATE_TO_CANCEL"));
    }

    @Test
    void tenCancellationsAtOnceMakeOneRefund() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        var answers = together(Collections.nCopies(10, () -> cancel(priya, id, "4800").andReturn().getResponse().getStatus()));
        assertThat(answers).containsOnly(200, 409).containsOnlyOnce(200);
        refunds(priya, id).andExpect(jsonPath("$", hasSize(1)));
        together(Collections.nCopies(4, () -> {
            run("Refunds.send");
            return true;
        }));
        assertThat(account(id, "PROVIDER_CLEARING")).isZero();
    }

    // ---- the company cancels

    @Test
    void whenTheCompanyCancelsEverybodyGetsTheWholePriceBack() throws Exception {
        var trip = trip(owner, SOON, 4800, true, "Colombo", "Jaffna");
        var first = paid(priya, trip, false, 3);
        var other = person("PASSENGER");
        var second = paid(other, trip, false, 5, 6);
        var paying = person("PASSENGER");
        var third = hold(paying, trip, false, 8);
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"Engine\"}")).andExpect(jsonPath("$.code").value("TRIP_HAS_PASSENGERS"));
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"Engine\", \"refundPassengers\": true}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
        assertMoney(first, 0, 0, 0, 0);
        assertMoney(second, 0, 0, 0, 0);
        refunds(other, second).andExpect(jsonPath("$[0].amount").value(9600.0)).andExpect(jsonPath("$[0].reason").value("TRIP_CANCELLED"));
        as(paying, get("/api/v1/bookings/" + third)).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(SENT.get(priya.phone())).contains("cancelled your trip", "4,800");
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isZero();
    }

    // ---- passengers who were moved

    @Test
    void theEarningsMoveWithThePassengerAndTheCommissionIsTakenOnce() throws Exception {
        var id = moved(4000);
        assertMoney(id, 4800, 480, 320, 4000);
        as(admin, get("/api/v1/admin/bookings/" + reference(id) + "/money")).andExpect(status().isOk()).andExpect(jsonPath("$.lines", hasSize(4)))
                .andExpect(jsonPath("$.companies[0].earns").value(0.0)).andExpect(jsonPath("$.companies[1].earns").value(4000.0));
        as(owner, get("/api/v1/admin/bookings/" + reference(id) + "/money")).andExpect(status().isForbidden());
        as(admin, get("/api/v1/admin/bookings/BK-NOTHING/money")).andExpect(status().isNotFound());

        cancel(priya, id, "4800").andExpect(jsonPath("$.code").value("ANSWER_MOVE_FIRST"));
        as(priya, post("/api/v1/bookings/" + id + "/move/accept")).andExpect(status().isOk());
        leavesIn(id, 300);
        cancel(priya, id, "2400").andExpect(status().isOk());
        assertMoney(id, 2400, 240, 160, 2000);
    }

    @Test
    void aDearerCompanyGetsWhatIsLeftAndARefusalLeavesNothing() throws Exception {
        var id = moved(5000);
        assertMoney(id, 4800, 480, 0, 4320);
        as(priya, post("/api/v1/bookings/" + id + "/move/refuse")).andExpect(status().isOk());
        assertMoney(id, 0, 0, 0, 0);
        refunds(priya, id).andExpect(jsonPath("$[0].reason").value("MOVE_REFUSED")).andExpect(jsonPath("$[0].amount").value(4800.0));
    }

    // ---- money that pays for nothing

    @Test
    void aWrongAmountWaitsForAnAdmin() throws Exception {
        var id = hold(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        var payment = read(as(priya, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}".formatted(id))), "$.id");
        var message = "{\"eventId\": \"%s\", \"paymentId\": \"%s\", \"paid\": true, \"amount\": 48.00, \"currency\": \"LKR\"}".formatted(UUID.randomUUID(), payment);
        mvc.perform(post("/api/v1/payments/webhooks/sandbox").header("X-Signature", secrets.fingerprint("sandbox-payment:" + message)).content(message))
                .andExpect(status().isNoContent());
        run("Refunds.send");
        var refund = refundOf(id);
        refunds(priya, id).andExpect(jsonPath("$[0].status").value("REQUESTED")).andExpect(jsonPath("$[0].amount").value(48.0));
        as(priya, post("/api/v1/admin/refunds/" + refund + "/approve")).andExpect(status().isForbidden());
        as(admin, get("/api/v1/admin/refunds")).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(refund), hasSize(1)));
        as(admin, post("/api/v1/admin/refunds/" + refund + "/approve")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("APPROVED"));
        as(admin, post("/api/v1/admin/refunds/" + refund + "/approve")).andExpect(jsonPath("$.code").value("REFUND_STATUS_WRONG"));
        run("Refunds.send");
        assertThat(account(id, "PROVIDER_CLEARING")).isZero();
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'REFUND_APPROVED' AND entity_id = ?::uuid").param(refund).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void aRefundThatTheProviderRefusesIsSentAgain() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        jdbc.sql("UPDATE payments SET provider = 'gone' WHERE booking_id = ?::uuid").param(id).update();
        cancel(priya, id, "4800").andExpect(status().isOk());
        run("Refunds.send");
        refunds(priya, id).andExpect(jsonPath("$[0].status").value("FAILED"));
        jdbc.sql("UPDATE payments SET provider = 'sandbox' WHERE booking_id = ?::uuid").param(id).update();
        as(admin, post("/api/v1/admin/refunds/" + refundOf(id) + "/approve")).andExpect(status().isOk());
        run("Refunds.send");
        refunds(priya, id).andExpect(jsonPath("$[0].status").value("SUCCEEDED"));
    }

    @Test
    void nobodyChangesTheRecords() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        cancel(priya, id, "4800");
        for (var sql : new String[] {
            "UPDATE commissions SET commission_amount = 1 WHERE booking_id = ?::uuid", "DELETE FROM ledger_entries WHERE booking_id = ?::uuid",
            "UPDATE refunds SET amount = 1 WHERE payment_id = (SELECT id FROM payments WHERE booking_id = ?::uuid)",
            "INSERT INTO refunds (payment_id, amount, reason) SELECT id, 1, 'PAID_TWICE' FROM payments WHERE booking_id = ?::uuid",
            "INSERT INTO commissions (booking_id, owner_id, entry, rule_id, customer_amount, commission_amount, provider_net) "
                    + "SELECT booking_id, owner_id, 'REFUND', rule_id, -1, 0, -1 FROM commissions WHERE booking_id = ?::uuid LIMIT 1"}) {
            org.assertj.core.api.Assertions.assertThatThrownBy(() -> jdbc.sql(sql).param(id).update()).as(sql).isInstanceOf(org.springframework.dao.DataAccessException.class);
        }
    }

    // ---- steps

    /** Priya paid 4,800 to one company and was moved to another with this price. */
    private String moved(int price) throws Exception {
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var to = trip(person("PASSENGER"), LATER.plusSeconds(600), price, true, "Colombo", "Jaffna");
        var id = paid(priya, from, false, 3);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        return id;
    }

    private ResultActions cancel(Person person, String booking, String refund) throws Exception {
        return as(person, post("/api/v1/bookings/" + booking + "/cancel").content(refund == null ? "{}" : "{\"refund\": %s}".formatted(refund)));
    }

    private ResultActions refunds(Person person, String booking) throws Exception {
        return as(person, get("/api/v1/bookings/" + booking + "/refunds"));
    }

    private void assertMoney(String booking, int customer, int commission, int held, int lastCompany) {
        var sums = jdbc.sql("SELECT concat_ws(' ', sum(customer_amount)::int, sum(commission_amount)::int, sum(held_amount)::int, sum(provider_net)::int) FROM commissions WHERE booking_id = ?::uuid")
                .param(booking).query(String.class).single();
        assertThat(sums).isEqualTo("%d %d %d %d".formatted(customer, commission, held, lastCompany));
    }

    private int account(String booking, String account) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE booking_id = ?::uuid AND account = ?").params(booking, account).query(Integer.class).single();
    }

    private String payment(String booking) {
        return jdbc.sql("SELECT status FROM payments WHERE booking_id = ?::uuid").param(booking).query(String.class).single();
    }

    private String refundOf(String booking) {
        return jdbc.sql("SELECT r.id::text FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.booking_id = ?::uuid").param(booking).query(String.class).single();
    }

    private String reference(String booking) {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
