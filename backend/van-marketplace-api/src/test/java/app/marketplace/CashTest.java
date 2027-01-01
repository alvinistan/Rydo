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
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.ResultActions;

/** Cash to the driver: only where an admin allows it, counted only when it is recorded, and with the same commission. */
@TestPropertySource(properties = "PAYOUT_HOUR=0")
class CashTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    private Person priya;
    private String trip;

    @BeforeEach
    void aTrip() throws Exception {
        priya = person("PASSENGER");
        trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
    }

    @Test
    void onlyWhereAnAdminAllowsIt() throws Exception {
        var id = hold(priya, trip, false, 3);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cashPossible").value(false)).andExpect(jsonPath("$.paymentMethod").value("ONLINE"));
        agree(priya, id).andExpect(jsonPath("$.code").value("CASH_NOT_ALLOWED"));
        assertThat(state(id)).isEqualTo("PENDING_PAYMENT");
        assertThatThrownBy(() -> jdbc.sql("UPDATE bookings SET payment_method = 'CASH' WHERE id = ?::uuid").param(id).update()).hasMessageContaining("cash is not enabled");

        allow(owner);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cashPossible").value(true));
        as(priya, post("/api/v1/bookings/" + id + "/cash").content("{}")).andExpect(jsonPath("$.code").value("NOTICE_NOT_ACCEPTED"));
        as(person("PASSENGER"), post("/api/v1/bookings/" + id + "/cash").content(NOTICE)).andExpect(status().isNotFound());
        agree(priya, id).andExpect(status().isOk()).andExpect(jsonPath("$.due").value(4800.0)).andExpect(jsonPath("$.collected").value(0.0));
        agree(priya, id).andExpect(status().isOk());
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.paymentMethod").value("CASH"))
                .andExpect(jsonPath("$.cashPossible").value(false));
        assertThat(tickets(priya, id)).hasSize(1);
        assertThat(booked(trip)).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("UPDATE bookings SET payment_method = 'ONLINE' WHERE id = ?::uuid").param(id).update()).hasMessageContaining("cannot change");
        release("VAN", trip).andExpect(status().isOk());
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].cash").value(true)).andExpect(jsonPath("$[0].companyGets").value(4320.0));
    }

    /** Scenario 10 of the brief. */
    @Test
    void whatIsDueIsNotCollected() throws Exception {
        var id = cash(priya, trip, 3);
        take(trip, id, 4800).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        assertThatThrownBy(() -> insert(id, 4800)).hasMessageContaining("cash is collected on the trip");
        finish(id);
        daily(owner);
        earnings(owner).andExpect(jsonPath("$.waiting[0].trip.state").value("CASH_OPEN")).andExpect(jsonPath("$.waiting[0].trip.cash").value(4800.0))
                .andExpect(jsonPath("$.waiting[0].trip.net").value(-480.0)).andExpect(jsonPath("$.nextAmount").value(0.0));
        payouts();
        earnings(owner).andExpect(jsonPath("$.payouts", hasSize(0)));
        as(admin, get("/api/v1/admin/cash")).andExpect(jsonPath("$[?(@.booking == '%s')].outstanding".formatted(reference(id))).value(4800.0));
        as(owner, get("/api/v1/admin/cash")).andExpect(status().isForbidden());

        // The commission of 480 is owed and taken from the next payout.
        take(trip, id, 4800).andExpect(status().isOk()).andExpect(jsonPath("$.outstanding").value(0.0));
        payouts();
        earnings(owner).andExpect(jsonPath("$.payouts[0].customers").value(4800.0)).andExpect(jsonPath("$.payouts[0].commission").value(480.0))
                .andExpect(jsonPath("$.payouts[0].cash").value(4800.0)).andExpect(jsonPath("$.payouts[0].amount").value(-480.0))
                .andExpect(jsonPath("$.payouts[0].state").value("NEXT_TIME")).andExpect(jsonPath("$.broughtForward").value(-480.0));
        as(admin, get("/api/v1/admin/cash")).andExpect(jsonPath("$[?(@.booking == '%s')]".formatted(reference(id)), hasSize(0)));
        assertThat(ledger("OWNER_PAYABLE", id)).isEqualTo(480);
        assertThat(ledger("CUSTOMER_PREPAYMENT", id)).isZero();
    }

    @Test
    void theDriverRecordsCashInParts() throws Exception {
        var id = cash(priya, trip, 3, 4);
        leavesIn(id, -1);
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
        as(driverOf(trip), get("/api/v1/driver/trips/" + trip + "/cash")).andExpect(jsonPath("$.due").value(9600.0)).andExpect(jsonPath("$.mayCollect").value(true))
                .andExpect(jsonPath("$.passengers[0].booking").value(reference(id))).andExpect(jsonPath("$.passengers[0].seats").isNotEmpty());
        for (var wrong : List.of("0", "-5", "10.001")) {
            as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/cash").content(body(UUID.randomUUID(), id, wrong))).andExpect(status().is4xxClientError());
        }
        var key = UUID.randomUUID();
        for (var again = 0; again < 2; again++) {
            as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/cash").content(body(key, id, "5000"))).andExpect(status().isOk())
                    .andExpect(jsonPath("$.collected").value(5000.0)).andExpect(jsonPath("$.passengers[0].taken", hasSize(1)));
        }
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/cash").content(body(key, id, "400"))).andExpect(jsonPath("$.code").value("KEY_REUSED"));
        take(trip, id, 4601).andExpect(jsonPath("$.code").value("CASH_TOO_MUCH"));
        assertThatThrownBy(() -> insert(id, 4601)).hasMessageContaining("more cash than is due");

        // The driver and the company at the same moment.
        var company = as(owner, get("/api/v1/trips/" + trip + "/cash")).andExpect(status().isOk());
        company.andExpect(jsonPath("$.outstanding").value(4600.0));
        var both = TravelSteps.<ResultActions>together(List.of(
                () -> take(trip, id, 4600), () -> as(owner, post("/api/v1/trips/" + trip + "/cash").content(body(UUID.randomUUID(), id, "4600")))));
        assertThat(both.stream().filter(answer -> answer.andReturn().getResponse().getStatus() == 200)).hasSize(1);
        as(priya, get("/api/v1/bookings/" + id + "/cash")).andExpect(jsonPath("$.outstanding").value(0.0)).andExpect(jsonPath("$.receipts", hasSize(2)));
        for (var change : List.of("UPDATE cash_collections SET amount_collected = 1 WHERE booking_id = ?::uuid", "DELETE FROM cash_collections WHERE booking_id = ?::uuid",
                "UPDATE cash_dues SET amount_due = 1 WHERE booking_id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(id).update()).as(change).isInstanceOf(org.springframework.dao.DataAccessException.class);
        }
    }

    /** Typed 4,300 instead of 4,800: the wrong record stops counting, until the money is in a payout. */
    @Test
    void theCompanyCorrectsAWrongRecord() throws Exception {
        var id = cash(priya, trip, 3);
        finish(id);
        daily(owner);
        take(trip, id, 4300).andExpect(jsonPath("$.passengers[0].taken[0].mayCorrect").doesNotExist());
        var receipt = read(as(owner, get("/api/v1/trips/" + trip + "/cash")).andExpect(jsonPath("$.passengers[0].taken[0].mayCorrect").value(true)),
                "$.passengers[0].taken[0].reference");
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        for (var other : List.of(stranger, priya, driverOf(trip))) {
            correct(other, receipt, "Mine").andExpect(status().is4xxClientError());
        }
        correct(owner, receipt, " ").andExpect(status().isBadRequest());
        correct(owner, "RC-UNKNOWN", "Typing mistake").andExpect(jsonPath("$.code").value("NO_RECEIPT"));
        for (var again = 0; again < 2; again++) {
            correct(owner, receipt, "Typing mistake").andExpect(status().isOk()).andExpect(jsonPath("$.outstanding").value(4800.0))
                    .andExpect(jsonPath("$.passengers[0].taken[0].corrected").value("Typing mistake")).andExpect(jsonPath("$.passengers[0].taken[0].mayCorrect").value(false));
        }
        assertThat(ledger("CUSTOMER_PREPAYMENT", id)).isEqualTo(4800);
        as(priya, get("/api/v1/bookings/" + id + "/cash")).andExpect(jsonPath("$.receipts", hasSize(0))).andExpect(jsonPath("$.outstanding").value(4800.0));
        as(driverOf(trip), get("/api/v1/driver/trips/" + trip + "/cash")).andExpect(jsonPath("$.passengers[0].taken", hasSize(0)));
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'CORRECT' AND entity_type = 'CASH_RECORD' AND actor_id = ?").param(owner.id())
                .query(Integer.class).single()).isEqualTo(1);
        payouts();
        earnings(owner).andExpect(jsonPath("$.payouts", hasSize(0)));

        take(trip, id, 4800).andExpect(status().isOk());
        assertThat(ledger("CUSTOMER_PREPAYMENT", id)).isZero();
        payouts();
        earnings(owner).andExpect(jsonPath("$.payouts[0].amount").value(-480.0));
        var right = jdbc.sql("SELECT receipt_reference FROM cash_collections WHERE booking_id = ?::uuid AND amount_collected = 4800").param(id).query(String.class).single();
        correct(owner, right, "Too late").andExpect(jsonPath("$.code").value("CASH_SETTLED"));
        as(owner, get("/api/v1/trips/" + trip + "/cash")).andExpect(jsonPath("$.passengers[0].taken[1].mayCorrect").value(false));
    }

    private ResultActions correct(Person person, String receipt, String reason) throws Exception {
        return as(person, post("/api/v1/trips/" + trip + "/cash/corrections").content("{\"receipt\": \"%s\", \"reason\": \"%s\"}".formatted(receipt, reason)));
    }

    @Test
    void nobodyElseSeesOrRecordsCash() throws Exception {
        var id = cash(priya, trip, 3);
        var online = paid(person("PASSENGER"), trip, false, 5);
        finish(id);
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        for (var person : List.of(stranger, priya)) {
            as(person, get("/api/v1/driver/trips/" + trip + "/cash")).andExpect(status().is4xxClientError());
            as(person, post("/api/v1/trips/" + trip + "/cash").content(body(UUID.randomUUID(), id, "4800"))).andExpect(status().is4xxClientError());
            as(person, post("/api/v1/driver/trips/" + trip + "/cash").content(body(UUID.randomUUID(), id, "4800"))).andExpect(status().is4xxClientError());
        }
        as(stranger, get("/api/v1/bookings/" + id + "/cash")).andExpect(status().isNotFound());
        take(trip, online, 4800).andExpect(jsonPath("$.code").value("NO_CASH"));
        assertThat(jdbc.sql("SELECT count(*) FROM cash_collections WHERE booking_id = ?::uuid").param(id).query(Integer.class).single()).isZero();
    }

    /** M4 of the design: Jana collects 4,800, earns 4,000 and owes 800. */
    @Test
    void theReceivingCompanyCollectsFromAMovedPassenger() throws Exception {
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var id = cash(priya, trip, 3);
        as(owner, post("/api/v1/trips/" + trip + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.move.refund").value(0.0));
        finish(id);
        as(owner, get("/api/v1/trips/" + trip + "/cash")).andExpect(jsonPath("$.passengers", hasSize(0)));
        take(to, id, 4800).andExpect(status().isOk());
        daily(owner);
        daily(jana);
        payouts();
        earnings(jana).andExpect(jsonPath("$.payouts[0].moved").value(4000.0)).andExpect(jsonPath("$.payouts[0].cash").value(4800.0))
                .andExpect(jsonPath("$.payouts[0].amount").value(-800.0));
        earnings(owner).andExpect(jsonPath("$.payouts[0].cash").value(0.0)).andExpect(jsonPath("$.payouts[0].amount").value(0.0));
        assertThat(ledger("PLATFORM_COMMISSION", id) + ledger("PLATFORM_DIFFERENCE", id)).isEqualTo(-800);
    }

    /** The driver says it on the trip. Then the company neither earns nor owes anything, and its payout does not wait. */
    @Test
    void whoDoesNotComePaysNothing() throws Exception {
        var id = cash(priya, trip, 3);
        var online = paid(person("PASSENGER"), trip, false, 5);
        leavesIn(id, -1);
        missed(trip, id, true).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
        missed(trip, id, true).andExpect(status().isOk());
        assertThat(state(id)).isEqualTo("NO_SHOW");
        take(trip, id, 4800).andExpect(jsonPath("$.code").value("NO_CASH"));
        assertThatThrownBy(() -> insert(id, 4800)).hasMessageContaining("cash is collected on the trip");
        // Until the end nothing about the money has changed.
        assertThat(ledger("OWNER_PAYABLE", id)).isEqualTo(-4320);
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/complete")).andExpect(status().isOk());
        assertThat(state(id)).isEqualTo("NO_SHOW");
        assertNothingEarned(id);
        daily(owner);
        as(admin, get("/api/v1/admin/cash")).andExpect(jsonPath("$[?(@.booking == '%s')]".formatted(reference(id)), hasSize(0)));
        assertThat(jdbc.sql("SELECT earning_state(?::uuid, 0, now())").param(id).query(String.class).single()).isEqualTo("READY");
        assertThat(state(online)).isEqualTo("COMPLETED");
    }

    /** The driver forgot it. The company can still say it after the trip, but not for a paid seat and not once cash was taken. */
    @Test
    void theCompanyCanSayItAfterTheTrip() throws Exception {
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var moved = cash(priya, trip, 3);
        var taken = cash(priya, trip, 4);
        var online = paid(person("PASSENGER"), trip, false, 5);
        as(owner, post("/api/v1/trips/" + trip + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        finish(moved);
        assertThat(ledger("PLATFORM_DIFFERENCE", moved)).isEqualTo(-320);
        take(to, taken, 100).andExpect(status().isOk());
        missed(to, taken, false, jana).andExpect(jsonPath("$.code").value("CASH_WAS_TAKEN"));
        missed(to, online, false, jana).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        missed(to, moved, false, owner).andExpect(status().isNotFound());
        missed(to, moved, true).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        missed(to, moved, false, jana).andExpect(status().isOk());
        missed(to, moved, false, jana).andExpect(status().isOk());
        assertNothingEarned(moved);
        assertThat(ledger("PLATFORM_DIFFERENCE", moved)).isZero();
        assertThatThrownBy(() -> jdbc.sql("UPDATE bookings SET status = 'CONFIRMED' WHERE id = ?::uuid").param(moved).update()).hasMessageContaining("only during the trip");
        as(jana, get("/api/v1/trips/" + to + "/passengers")).andExpect(jsonPath("$[?(@.missed == true)].companyGets").value(0));
    }

    @Test
    void whoCancelsPaysNothing() throws Exception {
        var id = cash(priya, trip, 3);
        leavesIn(id, 300);
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation.refund").value(0.0)).andExpect(jsonPath("$.cancellation.fee").value(0.0));
        as(priya, post("/api/v1/bookings/" + id + "/cancel").content("{\"refund\": 0}")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertNothingEarned(id);
        assertThat(booked(trip)).isZero();
    }

    @Test
    void whoRefusesTheMovePaysNothing() throws Exception {
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var id = cash(priya, trip, 3);
        as(owner, post("/api/v1/trips/" + trip + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        as(priya, post("/api/v1/bookings/" + id + "/move/refuse")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertNothingEarned(id);
    }

    @Test
    void whenTheCompanyCancelsNobodyPays() throws Exception {
        var id = cash(priya, trip, 3);
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"The van is broken\", \"refundPassengers\": true}")).andExpect(status().isOk());
        assertThat(state(id)).isEqualTo("CANCELLED");
        assertNothingEarned(id);
    }

    @Test
    void aCardPaymentThatArrivesLaterGoesBack() throws Exception {
        allow(owner);
        var id = hold(priya, trip, false, 3);
        var payment = read(as(priya, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}".formatted(id))), "$.id");
        agree(priya, id).andExpect(status().isOk());
        as(priya, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT reason FROM refunds WHERE payment_id = ?::uuid").param(payment).query(String.class).single()).isEqualTo("PAID_TWICE");
        assertThat(state(id)).isEqualTo("CONFIRMED");
    }

    @Test
    void nobodyReservesManySeatsWithoutPaying() throws Exception {
        for (var seat = 1; seat <= 3; seat++) {
            cash(priya, trip, seat);
        }
        var fourth = hold(priya, trip, false, 4);
        agree(priya, fourth).andExpect(jsonPath("$.code").value("TOO_MANY_CASH"));
        pay(priya, fourth);
        assertThat(state(fourth)).isEqualTo("CONFIRMED");
    }

    // ---- steps

    private static final String NOTICE = "{\"transferNotice\": \"2026-12\"}";

    private void allow(Person company) {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, value, effective, reason)
                SELECT 'CASH_PAYMENT', id, '{"enabled": true}', tstzrange(now(), NULL), 'Test' FROM owners o WHERE user_id = ?
                  AND NOT EXISTS (SELECT 1 FROM business_rules WHERE rule_key = 'CASH_PAYMENT' AND owner_id = o.id)
                """).param(company.id()).update();
    }

    private void daily(Person company) {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, value, effective, reason)
                SELECT 'PAYOUT', id, '{"frequency": "DAILY", "minimumAmount": 0, "hoursAfterTrip": 0, "automatic": true}', tstzrange(now(), NULL), 'Test'
                FROM owners WHERE user_id = ?
                """).param(company.id()).update();
    }

    private String cash(Person person, String trip, Integer... seats) throws Exception {
        allow(owner);
        var id = hold(person, trip, false, seats);
        agree(person, id).andExpect(status().isOk());
        return id;
    }

    private ResultActions agree(Person person, String id) throws Exception {
        return as(person, post("/api/v1/bookings/" + id + "/cash").content(NOTICE));
    }

    private ResultActions take(String trip, String id, int amount) throws Exception {
        return as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/cash").content(body(UUID.randomUUID(), id, String.valueOf(amount))));
    }

    private ResultActions missed(String trip, String id, boolean driver) throws Exception {
        return missed(trip, id, driver, driverOf(trip));
    }

    private ResultActions missed(String trip, String id, boolean driver, Person person) throws Exception {
        return as(person, post("/api/v1/" + (driver ? "driver/" : "") + "trips/" + trip + "/missed").content("{\"booking\": \"%s\"}".formatted(reference(id))));
    }

    private String body(UUID key, String id, String amount) {
        return "{\"id\": \"%s\", \"booking\": \"%s\", \"amount\": %s}".formatted(key, reference(id), amount);
    }

    private void insert(String id, int amount) {
        jdbc.sql("INSERT INTO cash_collections (booking_id, amount_collected, collected_by, collected_at, receipt_reference) VALUES (?::uuid, ?, ?, now(), ?)")
                .params(id, amount, priya.id(), UUID.randomUUID().toString()).update();
    }

    private void finish(String booking) throws Exception {
        leavesIn(booking, -1);
        var on = jdbc.sql("SELECT trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
        for (var step : List.of("start", "complete")) {
            as(driverOf(on), post("/api/v1/driver/trips/" + on + "/" + step)).andExpect(status().isOk());
        }
    }

    private void payouts() {
        jdbc.sql("DELETE FROM payout_runs").update();
        run("Payouts.run");
    }

    private ResultActions earnings(Person company) throws Exception {
        return as(company, get("/api/v1/owner/earnings")).andExpect(status().isOk());
    }

    private String reference(String id) {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private String state(String id) {
        return jdbc.sql("SELECT status FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private int ledger(String account, String id) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE account = ? AND booking_id = ?::uuid").params(account, id).query(Integer.class).single();
    }

    private void assertNothingEarned(String id) {
        assertThat(jdbc.sql("SELECT sum(abs(net) + abs(cash)) FROM (SELECT sum(provider_net) net, sum(cash_amount) cash FROM commissions WHERE booking_id = ?::uuid GROUP BY owner_id) x")
                .param(id).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT sum(customer_amount) + sum(commission_amount) + sum(held_amount) FROM commissions WHERE booking_id = ?::uuid").param(id).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT count(*) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.booking_id = ?::uuid").param(id).query(Integer.class).single()).isZero();
        for (var account : List.of("OWNER_PAYABLE", "CUSTOMER_PREPAYMENT", "PLATFORM_COMMISSION", "DIFFERENCE_HELD")) {
            assertThat(ledger(account, id)).as(account).isZero();
        }
    }
}
