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
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** A passenger complains, the team asks the company, and an admin decides what goes back and who pays for it. */
class ComplaintsTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    private Person priya;

    @BeforeEach
    void aPassenger() {
        priya = person("PASSENGER");
    }

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    @Test
    void bothSidesAreHeardButNotByEachOther() throws Exception {
        var booking = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        var ticket = complain(booking);
        // Until the team writes to it, the company does not know of the complaint.
        company(owner, ticket).andExpect(status().isNotFound());
        companyWrites(owner, ticket, "x").andExpect(status().isNotFound());

        write(ticket, "What happened on this trip?", "BOTH").andExpect(jsonPath("$.status").value("ANSWERED"));
        assertThat(told(owner, "COMPANY")).endsWith("COMPANY_ASKED");
        assertThat(told(priya, "PASSENGER")).contains("HELP_ANSWERED");
        write(ticket, "The tracking shows a long stop", "TEAM");
        write(ticket, "Sorry, Priya", "PERSON");
        company(owner, ticket).andExpect(jsonPath("$.messages", hasSize(1))).andExpect(jsonPath("$.messages[0].text").value("What happened on this trip?"));
        companyWrites(owner, ticket, "We had a flat tyre").andExpect(jsonPath("$.status").value("OPEN")).andExpect(jsonPath("$.messages", hasSize(2)));
        as(priya, get("/api/v1/help/" + ticket)).andExpect(jsonPath("$.messages", hasSize(3))).andExpect(jsonPath("$.messages[2].text").value("Sorry, Priya"));
        as(admin, get("/api/v1/admin/help/" + ticket)).andExpect(jsonPath("$.messages", hasSize(5))).andExpect(jsonPath("$.messages[4].company").value(true));

        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        for (var other : List.of(stranger, priya)) {
            company(other, ticket).andExpect(status().isNotFound());
            companyWrites(other, ticket, "x").andExpect(status().isNotFound());
        }
        for (var other : List.of(owner, priya)) {
            refund(other, ticket, "100", "COMPANY").andExpect(status().isForbidden());
        }
        as(owner, get("/api/v1/help/" + ticket)).andExpect(status().isNotFound());
    }

    @Test
    void theCompanyPaysAndTheCommissionStays() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var booking = paid(priya, trip, false, 3);
        var ticket = complain(booking);
        state(ticket).andExpect(jsonPath("$.complaint.state").value("TRIP_NOT_OVER"));
        refund(admin, ticket, "4000", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_TRIP_NOT_OVER"));
        finish(booking);
        state(ticket).andExpect(jsonPath("$.complaint.state").value("POSSIBLE")).andExpect(jsonPath("$.complaint.left").value(4800.0));
        refund(admin, ticket, "4800.01", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_TOO_MUCH"));
        refund(admin, ticket, "0", "COMPANY").andExpect(status().is4xxClientError());

        refund(admin, ticket, "4000", "COMPANY").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CLOSED"))
                .andExpect(jsonPath("$.complaint.decided").value(4000.0)).andExpect(jsonPath("$.complaint.payer").value("COMPANY"));
        assertThat(account(booking, "OWNER_PAYABLE")).isEqualTo(-320);
        assertThat(account(booking, "PLATFORM_COMMISSION")).isEqualTo(-480);
        assertThat(account(booking, "CUSTOMER_PREPAYMENT")).isZero();
        assertThat(told(owner, "COMPANY")).endsWith("COMPLAINT_YOU_PAY");
        assertThat(told(priya, "PASSENGER")).contains("COMPLAINT_REFUND");
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'COMPLAINT_REFUND' AND entity_id = ?::uuid").param(ticket).query(Integer.class).single()).isOne();
        as(admin, get("/api/v1/admin/bookings/" + reference(booking) + "/money")).andExpect(jsonPath("$.customer").value(800.0)).andExpect(jsonPath("$.commission").value(480.0))
                .andExpect(jsonPath("$.companies[0].earns").value(320.0));

        // While that is on its way nothing else goes back, then only the rest.
        var second = complain(booking);
        refund(admin, second, "100", "COMPANY").andExpect(jsonPath("$.code").value("COMPLAINT_REFUND_RUNNING"));
        run("Refunds.send");
        as(priya, get("/api/v1/bookings/" + booking + "/refunds")).andExpect(jsonPath("$[0].reason").value("COMPLAINT")).andExpect(jsonPath("$[0].status").value("SUCCEEDED"));
        refund(admin, second, "801", "PLATFORM").andExpect(jsonPath("$.code").value("COMPLAINT_TOO_MUCH"));
        refund(admin, second, "800", "PLATFORM").andExpect(status().isOk());
        run("Refunds.send");
        assertThat(account(booking, "PROVIDER_CLEARING")).isZero();
        state(complain(booking)).andExpect(jsonPath("$.complaint.state").value("NOTHING_LEFT"));
        refund(admin, ticket, "1", "PLATFORM").andExpect(jsonPath("$.code").value("HELP_CLOSED"));
    }

    @Test
    void thePlatformPaysAndTheCompanyKeepsItsEarnings() throws Exception {
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var booking = paid(priya, from, false, 3);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        finish(booking);
        var ticket = complain(booking);
        write(ticket, "What happened?", "BOTH");
        // The company that drove is asked, not the first one.
        company(jana, ticket).andExpect(status().isOk());
        company(owner, ticket).andExpect(status().isNotFound());
        refund(admin, ticket, "1000", "PLATFORM").andExpect(status().isOk());
        assertThat(told(jana, "COMPANY")).endsWith("COMPLAINT_WE_PAY");
        assertThat(account(booking, "COMPLAINT_COSTS")).isEqualTo(1000);
        assertThat(account(booking, "OWNER_PAYABLE")).isEqualTo(-4000);
        assertThat(account(booking, "PLATFORM_DIFFERENCE")).isEqualTo(-320);
        // The list of price differences still shows the whole difference.
        as(admin, get("/api/v1/admin/bookings/" + reference(booking) + "/money")).andExpect(jsonPath("$.customer").value(3800.0))
                .andExpect(jsonPath("$.platformDifference").value(-680.0));
    }

    @Test
    void tenDecisionsAtOnceMakeOneRefund() throws Exception {
        var booking = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        finish(booking);
        var tickets = List.of(complain(booking), complain(booking));
        var answers = together(Collections.nCopies(5, tickets).stream().flatMap(List::stream)
                .map(ticket -> (java.util.concurrent.Callable<Integer>) () -> refund(admin, ticket, "3000", "COMPANY").andReturn().getResponse().getStatus()).toList());
        assertThat(answers).containsOnlyOnce(200);
        assertThat(jdbc.sql("SELECT count(*) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.booking_id = ?::uuid").param(booking).query(Integer.class).single()).isOne();
    }

    @Test
    void afterALateCancellationTheRestCanGoBack() throws Exception {
        var booking = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        leavesIn(booking, 300);
        as(priya, post("/api/v1/bookings/" + booking + "/cancel").content("{\"refund\": 2400}")).andExpect(status().isOk());
        run("Refunds.send");
        var ticket = complain(booking);
        state(ticket).andExpect(jsonPath("$.complaint.back").value(2400.0)).andExpect(jsonPath("$.complaint.left").value(2400.0));
        refund(admin, ticket, "2400", "COMPANY").andExpect(status().isOk());
        assertThat(account(booking, "OWNER_PAYABLE")).isEqualTo(240);
    }

    @Test
    void theDatabaseRefusesALineWithoutItsRefund() throws Exception {
        var booking = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        finish(booking);
        assertThatThrownBy(() -> jdbc.sql("""
                INSERT INTO commissions (booking_id, owner_id, entry, rule_id, customer_amount, provider_net)
                SELECT booking_id, owner_id, 'COMPLAINT', rule_id, -100, -100 FROM commissions WHERE booking_id = ?::uuid LIMIT 1
                """).param(booking).update()).isInstanceOf(DataAccessException.class).hasMessageContaining("a complaint does not match its refund");
    }

    @Test
    void aQuestionWithoutABookingHasNoCompany() throws Exception {
        var ticket = read(as(priya, post("/api/v1/help").content("{\"topic\": \"OTHER\", \"text\": \"A question\"}")), "$.id");
        state(ticket).andExpect(jsonPath("$.complaint").doesNotExist());
        write(ticket, "x", "BOTH").andExpect(jsonPath("$.code").value("NO_COMPANY_TO_ASK"));
        refund(admin, ticket, "10", "PLATFORM").andExpect(jsonPath("$.code").value("NO_COMPANY_TO_ASK"));
    }

    // ---- steps

    private String complain(String booking) throws Exception {
        return read(as(priya, post("/api/v1/help").content("{\"topic\": \"DRIVER_OR_VAN\", \"bookingId\": \"%s\", \"text\": \"The van was three hours late\"}".formatted(booking)))
                .andExpect(status().isCreated()), "$.id");
    }

    private ResultActions write(String ticket, String text, String to) throws Exception {
        return as(admin, post("/api/v1/admin/help/" + ticket + "/messages").content("{\"text\": \"%s\", \"to\": \"%s\"}".formatted(text, to)));
    }

    private ResultActions state(String ticket) throws Exception {
        return as(admin, get("/api/v1/admin/help/" + ticket)).andExpect(status().isOk());
    }

    private ResultActions refund(Person person, String ticket, String amount, String payer) throws Exception {
        return as(person, post("/api/v1/admin/help/" + ticket + "/refund").content("{\"amount\": %s, \"payer\": \"%s\"}".formatted(amount, payer)));
    }

    private ResultActions company(Person person, String ticket) throws Exception {
        return as(person, get("/api/v1/owner/help/" + ticket));
    }

    private ResultActions companyWrites(Person person, String ticket, String text) throws Exception {
        return as(person, post("/api/v1/owner/help/" + ticket + "/messages").content("{\"text\": \"%s\"}".formatted(text)));
    }

    private void finish(String booking) throws Exception {
        leavesIn(booking, -1);
        var trip = jdbc.sql("SELECT trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
        for (var step : List.of("start", "complete")) {
            as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/" + step)).andExpect(status().isOk());
        }
    }

    private int account(String booking, String account) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE booking_id = ?::uuid AND account = ?").params(booking, account).query(Integer.class).single();
    }

    private String reference(String booking) {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
