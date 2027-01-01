package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.scheduling.config.ScheduledTaskHolder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Car owners are paid like the companies, but apart from them. */
@TestPropertySource(properties = "PAYOUT_HOUR=0")
class CarPayoutsTest extends CarBookingSteps {

    private static final String PAYOUTS = "/api/v1/car-sharing/owner/payouts";

    @BeforeEach
    void noOtherTransfers() {
        jdbc.sql("UPDATE payouts SET status = 'RETURNED', failure_reason = 'Test' WHERE status = 'CREATED'").update();
    }

    @Test
    void aCarOwnerIsPaidAfterTheTripAndAfterTheMoneyArrived() throws Exception {
        paidEveryDay(true);
        var first = paid(passenger, 1, 2);
        var second = paid(person("PASSENGER"), 3);
        payRun();
        payouts().andExpect(jsonPath("$.payouts", hasSize(0))).andExpect(jsonPath("$.nextAmount").value(0)).andExpect(jsonPath("$.waiting", hasSize(1)))
                .andExpect(jsonPath("$.waiting[0].trip.state").value("TRIP_NOT_FINISHED")).andExpect(jsonPath("$.waiting[0].trip.net").value(12150.0));
        drive(second);
        payRun();
        payouts().andExpect(jsonPath("$.payouts", hasSize(0))).andExpect(jsonPath("$.waiting[0].trip.state").value("MONEY_ON_THE_WAY"));
        deposit(first);
        payouts().andExpect(jsonPath("$.waiting", hasSize(2))).andExpect(jsonPath("$.nextAmount").value(8100.0));
        deposit(second);
        payRun();
        payRun();

        // Whoever did not come has paid all the same.
        payouts().andExpect(jsonPath("$.waiting", hasSize(0))).andExpect(jsonPath("$.payouts", hasSize(1))).andExpect(jsonPath("$.payouts[0].customers").value(13500.0))
                .andExpect(jsonPath("$.payouts[0].commission").value(1350.0)).andExpect(jsonPath("$.payouts[0].amount").value(12150.0))
                .andExpect(jsonPath("$.payouts[0].service").value("CAR_SHARING")).andExpect(jsonPath("$.payouts[0].state").value("READY"))
                .andExpect(jsonPath("$.bank").exists());
        var payout = payout();
        as(owner, get(PAYOUTS + "/" + payout)).andExpect(jsonPath("$.trips", hasSize(1))).andExpect(jsonPath("$.trips[0].tripId").value(trip))
                .andExpect(jsonPath("$.trips[0].bookings").value(2)).andExpect(jsonPath("$.trips[0].from.nameEn").value("Colombo"));
    }

    @Test
    void carsAndVansAreKeptApart() throws Exception {
        var payout = readyPayout();
        as(owner, get("/api/v1/owner/earnings")).andExpect(jsonPath("$.payouts", hasSize(0))).andExpect(jsonPath("$.waiting", hasSize(0)));
        as(owner, get("/api/v1/owner/earnings/" + payout)).andExpect(status().isNotFound());
        as(admin, get("/api/v1/admin/payouts")).andExpect(jsonPath("$.payouts[?(@.payout.id == '%s')]".formatted(payout), hasSize(0)));
        as(admin, get("/api/v1/admin/payouts?service=CAR_SHARING")).andExpect(jsonPath("$.payouts[?(@.payout.id == '%s')]".formatted(payout), hasSize(1)));
        as(admin, post("/api/v1/admin/payout-files")).andExpect(jsonPath("$.code").value("NOTHING_TO_SEND"));

        var file = id(as(admin, post("/api/v1/admin/payout-files?service=CAR_SHARING")).andExpect(status().isCreated()).andExpect(jsonPath("$.transfers").value(1)));
        as(admin, get("/api/v1/admin/payouts")).andExpect(jsonPath("$.files[?(@.id == '%s')]".formatted(file), hasSize(0)));
        as(admin, get("/api/v1/admin/payouts?service=CAR_SHARING")).andExpect(jsonPath("$.files[?(@.id == '%s')]".formatted(file), hasSize(1)));
        assertThat(as(admin, get("/api/v1/admin/payout-files/" + file)).andReturn().getResponse().getContentAsString()).contains("4050.00");
        as(admin, post("/api/v1/admin/payout-files/" + file + "/paid").content("{\"bankReference\": \"B-7\"}")).andExpect(status().isOk());
        payouts().andExpect(jsonPath("$.payouts[0].state").value("PAID"));
        assertThat(owed()).isZero();
        assertThat(told(owner, "CAR_OWNER")).endsWith("PAYOUT_PAID");
        assertThat(told(owner, "COMPANY")).doesNotContain("PAYOUT_PAID");
    }

    @Test
    void onlyTheOwnerAndAdminsSeeIt() throws Exception {
        var payout = readyPayout();
        as(passenger, get(PAYOUTS + "/" + payout)).andExpect(status().is4xxClientError());
        as(owner, get("/api/v1/admin/payouts?service=CAR_SHARING")).andExpect(status().isForbidden());
        mvc.perform(get(PAYOUTS)).andExpect(status().isUnauthorized());
    }

    @Test
    void afterALateCancellationTheOwnerGetsItsPart() throws Exception {
        paidEveryDay(true);
        var id = paid(passenger, 1);
        departs("5 hours");
        as(passenger, post(BOOKINGS + "/" + id + "/cancel").content("{\"refund\": 2250}")).andExpect(status().isOk());
        payRun();
        payouts().andExpect(jsonPath("$.payouts", hasSize(0)));
        deposit(id);
        payRun();
        payouts().andExpect(jsonPath("$.payouts[0].customers").value(2250.0)).andExpect(jsonPath("$.payouts[0].commission").value(225.0))
                .andExpect(jsonPath("$.payouts[0].amount").value(2025.0));
    }

    @Test
    void theServiceFeeIsNotPaidToTheOwner() throws Exception {
        fee(100);
        paidEveryDay(true);
        var id = paid(passenger, 1);
        drive();
        deposit(id);
        payRun();
        payouts().andExpect(jsonPath("$.payouts[0].customers").value(4500.0)).andExpect(jsonPath("$.payouts[0].amount").value(4050.0));
    }

    @Test
    void theRuleForCarOwnersIsTheirOwn() throws Exception {
        paidEveryDay(false);
        var id = paid(passenger, 1);
        drive();
        deposit(id);
        payRun();
        payouts().andExpect(jsonPath("$.payouts[0].state").value("TO_APPROVE"));
        as(admin, post("/api/v1/admin/payouts/" + payout() + "/approve")).andExpect(status().isOk()).andExpect(jsonPath("$.payout.state").value("READY"));
        // The van rule still pays on Fridays only.
        assertThat(jdbc.sql("SELECT value->>'frequency' FROM business_rule('PAYOUT', ?, NULL, now())").param(company()).query(String.class).single()).isEqualTo("WEEKLY");
    }

    @Test
    void theDatabaseKeepsStatementsAsTheyAre() throws Exception {
        var payout = readyPayout();
        for (var change : List.of("UPDATE cs_money_lines SET settlement_id = NULL WHERE settlement_id = ?::uuid",
                "UPDATE cs_money_lines SET commission_amount = 1 WHERE settlement_id = ?::uuid", "DELETE FROM cs_money_lines WHERE settlement_id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(payout).update()).as(change).isInstanceOf(DataAccessException.class);
        }
        assertThatThrownBy(() -> jdbc.sql("""
                WITH f AS (INSERT INTO payout_files (transfer_count, total_amount, created_by) VALUES (1, 4050, ?) RETURNING id)
                UPDATE payouts SET status = 'SENT', file_id = (SELECT id FROM f) WHERE settlement_id = ?::uuid
                """).params(admin.id(), payout).update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void aHoldKeepsTheMoneyUntilAnAdminReleasesIt() throws Exception {
        var payout = readyPayout();
        as(admin, hold("  ")).andExpect(status().isBadRequest());
        as(admin, hold("Safety report CS-1")).andExpect(status().isCreated()).andExpect(jsonPath("$[0].reason").value("Safety report CS-1"))
                .andExpect(jsonPath("$[0].placedBy").exists()).andExpect(jsonPath("$[0].releasedAt").doesNotExist());
        as(admin, hold("Again")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PAYOUT_HELD_ALREADY"));

        // The owner knows that it waits, and not why.
        var seen = payouts().andExpect(jsonPath("$.payouts[0].state").value("ON_HOLD")).andExpect(jsonPath("$.heldSince").exists()).andReturn().getResponse().getContentAsString();
        assertThat(seen).doesNotContain("CS-1");
        assertThat(told(owner, "CAR_OWNER")).endsWith("PAYOUT_ON_HOLD");
        as(admin, get("/api/v1/admin/payouts?service=CAR_SHARING")).andExpect(jsonPath("$.payouts[?(@.payout.id == '%s')].heldBecause".formatted(payout)).value("Safety report CS-1"));

        payRun();
        as(admin, post("/api/v1/admin/payout-files?service=CAR_SHARING")).andExpect(jsonPath("$.code").value("NOTHING_TO_SEND"));
        assertThatThrownBy(() -> jdbc.sql("UPDATE payouts SET status = 'SENT' WHERE settlement_id = ?::uuid").param(payout).update())
                .isInstanceOf(DataAccessException.class).hasMessageContaining("on hold");

        as(admin, post(holds() + "/release")).andExpect(status().isOk()).andExpect(jsonPath("$[0].releasedBy").exists());
        as(admin, post(holds() + "/release")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PAYOUT_NOT_HELD"));
        payouts().andExpect(jsonPath("$.payouts[0].state").value("READY")).andExpect(jsonPath("$.heldSince").doesNotExist());
        assertThat(told(owner, "CAR_OWNER")).endsWith("PAYOUT_GOES_ON");
        as(admin, post("/api/v1/admin/payout-files?service=CAR_SHARING")).andExpect(status().isCreated()).andExpect(jsonPath("$.transfers").value(1));
        as(admin, get(holds())).andExpect(jsonPath("$", hasSize(1)));
    }

    @Test
    void aHoldFromBeforeThePayoutDayStopsItToo() throws Exception {
        paidEveryDay(true);
        var id = paid(passenger, 1);
        as(admin, hold("Safety report")).andExpect(status().isCreated());
        drive();
        deposit(id);
        payRun();
        payouts().andExpect(jsonPath("$.payouts[0].state").value("ON_HOLD"));
        assertThat(jdbc.sql("SELECT count(*) FROM payouts WHERE settlement_id = ?::uuid").param(payout()).query(Integer.class).single()).isZero();
        as(admin, post(holds() + "/release")).andExpect(status().isOk());
        payouts().andExpect(jsonPath("$.payouts[0].state").value("READY"));
    }

    @Test
    void onlyAdminsHoldPayouts() throws Exception {
        for (var person : List.of(owner, passenger)) {
            as(person, hold("I want it")).andExpect(status().isForbidden());
            as(person, get(holds())).andExpect(status().isForbidden());
            as(person, post(holds() + "/release")).andExpect(status().isForbidden());
        }
        as(admin, post("/api/v1/admin/car-sharing/owners/" + UUID.randomUUID() + "/payout-holds").content("{\"reason\": \"Nobody\"}")).andExpect(status().isNotFound());
    }

    // ---- steps

    private String holds() {
        return "/api/v1/admin/car-sharing/owners/" + company() + "/payout-holds";
    }

    private MockHttpServletRequestBuilder hold(String reason) {
        return post(holds()).content("{\"reason\": \"%s\"}".formatted(reason));
    }

    private String readyPayout() throws Exception {
        paidEveryDay(true);
        var id = paid(passenger, 1);
        drive();
        deposit(id);
        payRun();
        return payout();
    }

    /** The trip is over, as if time had passed. */
    private void drive(String... absent) throws Exception {
        departs("-9 hours");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": [%s]}".formatted(absent.length == 0 ? "" : '"' + absent[0] + '"'))).andExpect(status().isOk());
    }

    private void deposit(String booking) throws Exception {
        var payment = jdbc.sql("SELECT id::text FROM payments WHERE cs_booking_id = ?::uuid").param(booking).query(String.class).single();
        var amount = jdbc.sql("SELECT amount FROM payments WHERE id = ?::uuid").param(payment).query(BigDecimal.class).single();
        as(admin, post("/api/v1/admin/deposits").content("{\"reference\": \"D-%s\", \"receivedOn\": \"%s\", \"paymentIds\": [\"%s\"], \"fee\": 100, \"refunds\": 0, \"arrived\": %s}"
                .formatted(UUID.randomUUID(), TODAY.minusDays(1), payment, amount.subtract(BigDecimal.valueOf(100))))).andExpect(status().isCreated());
    }

    private void paidEveryDay(boolean automatic) {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason) VALUES ('PAYOUT', ?, 'CAR_SHARING',
                  jsonb_build_object('frequency', 'DAILY', 'minimumAmount', 0, 'hoursAfterTrip', 0, 'automatic', ?::boolean), tstzrange(now(), NULL), 'Test')
                """).params(company(), automatic).update();
    }

    /** Only for this owner. */
    private void fee(int amount) {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, product_type, value, effective, reason)
                VALUES ('CS_PASSENGER_FEE', ?, 'CAR_SHARING', jsonb_build_object('amount', ?::int), tstzrange(now(), NULL), 'Test')
                """).params(company(), amount).update();
    }

    /** Runs again even when today was done already. */
    private void payRun() {
        jdbc.sql("DELETE FROM payout_runs").update();
        context.getBeansOfType(ScheduledTaskHolder.class).values().stream().flatMap(holder -> holder.getScheduledTasks().stream())
                .filter(task -> task.toString().endsWith("Payouts.run")).findFirst().orElseThrow().getTask().getRunnable().run();
        // On a Friday the run also pays people of other tests.
        jdbc.sql("UPDATE payouts SET status = 'RETURNED', failure_reason = 'Test' WHERE status = 'CREATED' AND owner_id <> ?").param(company()).update();
    }

    private ResultActions payouts() throws Exception {
        return as(owner, get(PAYOUTS)).andExpect(status().isOk());
    }

    private String payout() throws Exception {
        return JsonPath.read(payouts().andReturn().getResponse().getContentAsString(), "$.payouts[0].id");
    }

    private UUID company() {
        return jdbc.sql("SELECT id FROM owners WHERE user_id = ?").param(owner.id()).query(UUID.class).single();
    }

    private int owed() {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE account = 'OWNER_PAYABLE' AND owner_id = ?").param(company()).query(Integer.class).single();
    }
}
