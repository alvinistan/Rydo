package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Collections;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.scheduling.config.ScheduledTaskHolder;
import org.springframework.test.web.servlet.ResultActions;

/** An admin decides what goes back after a complaint about a shared car, and whether the owner or the platform pays. */
class CarComplaintsTest extends CarBookingSteps {

    private String booking;

    @BeforeEach
    void aPaidSeatWithAServiceFee() throws Exception {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason)
                VALUES ('CS_PASSENGER_FEE', ?, 'CAR_SHARING', jsonb_build_object('amount', 100), tstzrange(now(), NULL), 'Test')
                """).param(company()).update();
        booking = paid(passenger, 1);
    }

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    @Test
    void theOwnerPaysAndTheCommissionStays() throws Exception {
        var ticket = complain(passenger, "MORE_MONEY");
        state(ticket).andExpect(jsonPath("$.complaint.state").value("TRIP_NOT_OVER"));
        refund(admin, ticket, "500", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_TRIP_NOT_OVER"));
        drive();
        state(ticket).andExpect(jsonPath("$.complaint.state").value("POSSIBLE")).andExpect(jsonPath("$.complaint.left").value(4600.0));
        refund(admin, ticket, "4600.01", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_TOO_MUCH"));
        for (var other : new Person[] {owner, passenger}) {
            refund(other, ticket, "500", "PLATFORM").andExpect(status().isForbidden());
        }

        refund(admin, ticket, "500", "COMPANY").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CLOSED"))
                .andExpect(jsonPath("$.complaint.decided").value(500.0)).andExpect(jsonPath("$.complaint.payer").value("COMPANY"));
        assertThat(account("OWNER_PAYABLE")).isEqualTo(-3550);
        assertThat(account("PLATFORM_COMMISSION")).isEqualTo(-450);
        assertThat(account("SERVICE_FEES")).isEqualTo(-100);
        assertThat(account("CUSTOMER_PREPAYMENT")).isZero();
        assertThat(told(owner, "CAR_OWNER")).contains("COMPLAINT_YOU_PAY");
        assertThat(told(passenger, "PASSENGER")).contains("COMPLAINT_REFUND");
        as(admin, get("/api/v1/admin/car-sharing/bookings/" + reference())).andExpect(jsonPath("$.money.paid").value(4100.0)).andExpect(jsonPath("$.money.fee").value(100.0))
                .andExpect(jsonPath("$.money.commission").value(450.0)).andExpect(jsonPath("$.money.ownerGets").value(3550.0)).andExpect(jsonPath("$.money.platformPaid").value(0));
        as(owner, get("/api/v1/car-sharing/owner/earnings")).andExpect(jsonPath("$.trips[0].earns").value(3550.0));

        // While that is on its way nothing else goes back, then only the rest.
        var second = complain(passenger, "RUDE");
        refund(admin, second, "100", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_REFUND_RUNNING"));
        sendRefunds();
        refund(admin, second, "4100", "PLATFORM").andExpect(status().isOk());
        sendRefunds();
        assertThat(account("PROVIDER_CLEARING")).isZero();
        assertThat(account("OWNER_PAYABLE")).isEqualTo(-3550);
        state(complain(passenger, "RUDE")).andExpect(jsonPath("$.complaint.state").value("NOTHING_LEFT"));
    }

    @Test
    void thePlatformPaysAndTheOwnerKeepsTheEarning() throws Exception {
        drive();
        refund(admin, complain(passenger, "DIFFERENT_CAR"), "4600", "PLATFORM").andExpect(status().isOk());
        assertThat(account("COMPLAINT_COSTS")).isEqualTo(4600);
        assertThat(account("OWNER_PAYABLE")).isEqualTo(-4050);
        assertThat(told(owner, "CAR_OWNER")).contains("COMPLAINT_WE_PAY");
        as(admin, get("/api/v1/admin/car-sharing/bookings/" + reference())).andExpect(jsonPath("$.money.paid").value(0)).andExpect(jsonPath("$.money.fee").value(100.0))
                .andExpect(jsonPath("$.money.ownerGets").value(4050.0)).andExpect(jsonPath("$.money.platformPaid").value(4600.0))
                .andExpect(jsonPath("$.steps[-1].what").value("COMPLAINT_PAID"));
    }

    @Test
    void tenDecisionsAtOnceMakeOneRefund() throws Exception {
        drive();
        var ticket = complain(passenger, "RUDE");
        var answers = TravelSteps.together(Collections.nCopies(10, (java.util.concurrent.Callable<Integer>) () ->
                refund(admin, ticket, "3000", "COMPANY").andReturn().getResponse().getStatus()));
        assertThat(answers).containsOnlyOnce(200);
        assertThat(account("OWNER_PAYABLE")).isEqualTo(-1050);
    }

    @Test
    void anOwnerWhoComplainsGetsNoRefund() throws Exception {
        drive();
        var ticket = complain(owner, "RUDE");
        state(ticket).andExpect(jsonPath("$.complaint").doesNotExist());
        refund(admin, ticket, "100", "PLATFORM").andExpect(jsonPath("$.code").value("NO_COMPANY_TO_ASK"));
    }

    // ---- steps

    private UUID company() {
        return jdbc.sql("SELECT id FROM owners WHERE user_id = ?").param(owner.id()).query(UUID.class).single();
    }

    private void drive() throws Exception {
        departs("-9 hours");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": []}")).andExpect(status().isOk());
    }

    private String complain(Person person, String topic) throws Exception {
        return id(as(person, post("/api/v1/help").content("{\"topic\": \"%s\", \"carBookingId\": \"%s\", \"text\": \"It was not as agreed\"}".formatted(topic, booking)))
                .andExpect(status().isCreated()));
    }

    private ResultActions state(String ticket) throws Exception {
        return as(admin, get("/api/v1/admin/help/" + ticket)).andExpect(status().isOk());
    }

    private ResultActions refund(Person person, String ticket, String amount, String payer) throws Exception {
        return as(person, post("/api/v1/admin/help/" + ticket + "/refund").content("{\"amount\": %s, \"payer\": \"%s\"}".formatted(amount, payer)));
    }

    private void sendRefunds() {
        context.getBeansOfType(ScheduledTaskHolder.class).values().stream().flatMap(holder -> holder.getScheduledTasks().stream())
                .filter(task -> task.toString().endsWith("Refunds.send")).findFirst().orElseThrow().getTask().getRunnable().run();
    }

    private int account(String account) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE cs_booking_id = ?::uuid AND account = ?").params(booking, account).query(Integer.class).single();
    }

    private String reference() {
        return jdbc.sql("SELECT reference FROM cs_bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
