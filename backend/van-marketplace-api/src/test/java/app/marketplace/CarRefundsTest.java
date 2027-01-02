package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.ResultActions;

/** Paid seats in a shared car that are given up, and what the owner and the platform keep. A seat costs LKR 4,500. */
class CarRefundsTest extends CarBookingSteps {

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    @Test
    void inTheFreeTimeEverythingComesBack() throws Exception {
        inFiveDays();
        var id = paid(passenger, 1, 2);
        assertMoney(id, 9000, 0, 900, 8100);
        booking(passenger, id).andExpect(jsonPath("$.cancellation.refund").value(9000.0)).andExpect(jsonPath("$.cancellation.fee").value(0.0));
        earnings().andExpect(jsonPath("$.coming").value(8100.0)).andExpect(jsonPath("$.trips[0].seats").value(2)).andExpect(jsonPath("$.trips[0].commission").value(900.0));

        cancel(passenger, id, null).andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        cancel(passenger, id, "4500").andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        cancel(person("PASSENGER"), id, "9000").andExpect(status().isNotFound());
        cancel(passenger, id, "9000").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.cancellation").doesNotExist())
                .andExpect(jsonPath("$.ticket.status").value("CANCELLED")).andExpect(jsonPath("$.ownerPhone").doesNotExist());
        cancel(passenger, id, "9000").andExpect(jsonPath("$.code").value("BOOKING_STATUS_WRONG"));
        assertMoney(id, 0, 0, 0, 0);
        assertThat(SENT.get(owner.phone())).contains("A passenger cancelled", "Colombo - Jaffna");
        earnings().andExpect(jsonPath("$.trips", hasSize(0)));
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(0)));

        refunds(passenger, id).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].status").value("APPROVED")).andExpect(jsonPath("$[0].amount").value(9000.0));
        sendRefunds();
        refunds(passenger, id).andExpect(jsonPath("$[0].status").value("SUCCEEDED")).andExpect(jsonPath("$[0].test").value(true));
        refunds(person("PASSENGER"), id).andExpect(status().isNotFound());
        assertThat(payment(id)).isEqualTo("REFUNDED");
        assertThat(account(id, "PROVIDER_CLEARING")).isZero();
        assertThat(account(id, "CUSTOMER_PREPAYMENT")).isZero();
        // The same seats are on sale again.
        paid(person("PASSENGER"), 1, 2);
    }

    @Test
    void lessThanThreeDaysBeforeEightyPercentComesBack() throws Exception {
        inHours(60);
        var id = paid(passenger, 1, 2);
        booking(passenger, id).andExpect(jsonPath("$.cancellation.percent").value(80)).andExpect(jsonPath("$.cancellation.refund").value(7200.0)).andExpect(jsonPath("$.refundSteps", hasSize(4)));
        cancel(passenger, id, "7200").andExpect(status().isOk());
        assertMoney(id, 1800, 0, 180, 1620);
    }

    @Test
    void inTheLastHoursHalfComesBackAndTheCommissionShrinks() throws Exception {
        inHours(10);
        var id = paid(passenger, 1);
        booking(passenger, id).andExpect(jsonPath("$.cancellation.refund").value(2250.0)).andExpect(jsonPath("$.cancellation.fee").value(2250.0));
        cancel(passenger, id, "4500").andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        cancel(passenger, id, "2250").andExpect(status().isOk());
        assertMoney(id, 2250, 0, 225, 2025);
        sendRefunds();
        assertThat(payment(id)).isEqualTo("PARTIALLY_REFUNDED");
        assertThat(account(id, "PROVIDER_CLEARING")).isEqualTo(2250);
        assertThat(account(id, "OWNER_PAYABLE")).isEqualTo(-2025);
        assertThat(account(id, "PLATFORM_COMMISSION")).isEqualTo(-225);
        earnings().andExpect(jsonPath("$.trips[0].seats").value(0)).andExpect(jsonPath("$.trips[0].earns").value(2025.0));
    }

    @Test
    void theServiceFeeBelongsToThePlatformAndComesBackInTheSamePart() throws Exception {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason)
                SELECT 'CS_PASSENGER_FEE', owner_id, 'CAR_SHARING', '{"amount": 100}', tstzrange(now(), NULL), 'Test' FROM cs_trips WHERE id = ?::uuid
                """).param(trip).update();
        inHours(10);
        var id = paid(passenger, 1);
        assertMoney(id, 4600, 100, 450, 4050);
        assertThat(account(id, "SERVICE_FEES")).isEqualTo(-100);
        cancel(passenger, id, "2300").andExpect(status().isOk());
        assertMoney(id, 2300, 50, 225, 2025);
        assertThat(account(id, "SERVICE_FEES")).isEqualTo(-50);
        var other = paid(person("PASSENGER"), 2);
        cancelTrip(true).andExpect(status().isOk());
        assertMoney(other, 0, 0, 0, 0);
    }

    @Test
    void aTripThatHasLeftCannotBeCancelledByThePassenger() throws Exception {
        var id = paid(passenger, 1);
        jdbc.sql("ALTER TABLE cs_trips DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE cs_trips SET departs_at = now() - interval '1 minute' WHERE id = ?::uuid").param(trip).update();
        jdbc.sql("ALTER TABLE cs_trips ENABLE TRIGGER USER").update();
        booking(passenger, id).andExpect(jsonPath("$.cancellation").doesNotExist());
        cancel(passenger, id, "4500").andExpect(jsonPath("$.code").value("TOO_LATE_TO_CANCEL"));
    }

    @Test
    void tenCancellationsAtOnceMakeOneRefund() throws Exception {
        inFiveDays();
        var id = paid(passenger, 1);
        Callable<Integer> cancel = () -> cancel(passenger, id, "4500").andReturn().getResponse().getStatus();
        try (var pool = Executors.newFixedThreadPool(10)) {
            var answers = pool.invokeAll(java.util.Collections.nCopies(10, cancel));
            var ok = 0;
            for (var answer : answers) {
                ok += answer.get() == 200 ? 1 : 0;
            }
            assertThat(ok).isEqualTo(1);
        }
        refunds(passenger, id).andExpect(jsonPath("$", hasSize(1)));
    }

    @Test
    void whenTheOwnerCancelsEverybodyGetsEverythingBack() throws Exception {
        inHours(10);
        var first = paid(passenger, 1);
        var other = person("PASSENGER");
        var second = paid(other, 2);
        var paying = person("PASSENGER");
        var third = held(paying, 3);
        cancelTrip(false).andExpect(jsonPath("$.code").value("TRIP_HAS_PASSENGERS"));
        cancelTrip(true).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertMoney(first, 0, 0, 0, 0);
        assertMoney(second, 0, 0, 0, 0);
        refunds(other, second).andExpect(jsonPath("$[0].amount").value(4500.0)).andExpect(jsonPath("$[0].reason").value("TRIP_CANCELLED"));
        booking(paying, third).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(SENT.get(passenger.phone())).contains("cancelled your trip", "4,500");
        // Nobody can pay for it any more, and the car is free for another trip.
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isZero();
        as(admin, get("/api/v1/admin/refunds")).andExpect(status().isOk()).andExpect(jsonPath("$[?(@.booking == '" + reference(second) + "')]", hasSize(1)));
    }

    @Test
    void theRecordsCannotBeChangedOrInvented() throws Exception {
        var id = paid(passenger, 1);
        var line = "INSERT INTO cs_money_lines (booking_id, owner_id, entry, customer_amount, commission_amount) SELECT booking_id, owner_id, 'BOOKING', 1, 0 "
                + "FROM cs_money_lines WHERE booking_id = ?::uuid";
        for (var sql : List.of("UPDATE cs_money_lines SET commission_amount = 1 WHERE booking_id = ?::uuid", "DELETE FROM cs_money_lines WHERE booking_id = ?::uuid", line)) {
            assertThatThrownBy(() -> jdbc.sql(sql).param(id).update()).as(sql).isInstanceOf(DataAccessException.class);
        }
        as(passenger, get("/api/v1/car-sharing/owner/earnings")).andExpect(status().is4xxClientError());
    }

    // ---- steps

    private void sendRefunds() {
        ReflectionTestUtils.invokeMethod(context.getBean("refunds"), "send");
    }

    private void inFiveDays() throws Exception {
        trip = draft(5, 3);
        publish(trip).andExpect(status().isOk());
    }

    /** Another trip of the same owner, instead of the first one: at some times of the day the two would be on the road together. */
    private void inHours(int hours) throws Exception {
        cancelTrip(false).andExpect(status().isOk());
        trip = com.jayway.jsonpath.JsonPath.read(create(journey(3, 4500), Instant.now().plus(hours, ChronoUnit.HOURS).truncatedTo(ChronoUnit.MINUTES))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$[0].id");
        publish(trip).andExpect(status().isOk());
    }

    private ResultActions cancel(Person person, String booking, String refund) throws Exception {
        return as(person, post(BOOKINGS + "/" + booking + "/cancel").content(refund == null ? "{}" : "{\"refund\": %s}".formatted(refund)));
    }

    private ResultActions cancelTrip(boolean refund) throws Exception {
        return as(owner, post(MINE + "/" + trip + "/cancel").content("{\"refundPassengers\": " + refund + "}"));
    }

    private ResultActions refunds(Person person, String booking) throws Exception {
        return as(person, get(BOOKINGS + "/" + booking + "/refunds"));
    }

    private ResultActions earnings() throws Exception {
        return as(owner, get("/api/v1/car-sharing/owner/earnings")).andExpect(status().isOk());
    }

    private void assertMoney(String booking, int customer, int fee, int commission, int owner) {
        assertThat(jdbc.sql("SELECT concat_ws(' ', sum(customer_amount)::int, sum(fee_amount)::int, sum(commission_amount)::int, sum(owner_amount)::int) FROM cs_money_lines WHERE booking_id = ?::uuid")
                .param(booking).query(String.class).single()).isEqualTo("%d %d %d %d".formatted(customer, fee, commission, owner));
    }

    private int account(String booking, String account) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE cs_booking_id = ?::uuid AND account = ?").params(booking, account).query(Integer.class).single();
    }

    private String payment(String booking) {
        return jdbc.sql("SELECT status FROM payments WHERE cs_booking_id = ?::uuid").param(booking).query(String.class).single();
    }

    private String reference(String booking) {
        return jdbc.sql("SELECT reference FROM cs_bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
