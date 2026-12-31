package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import jakarta.validation.ValidatorFactory;
import com.jayway.jsonpath.JsonPath;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.ResultMatcher;

/** Companies are paid after the trip, from money that has arrived, once, and only to their approved account. */
@TestPropertySource(properties = "PAYOUT_HOUR=0")
class PayoutsTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    private Person priya;

    @BeforeEach
    void aPassenger() {
        priya = person("PASSENGER");
    }

    @Test
    void aCompanyIsPaidAfterTheTripAndAfterTheMoneyArrived() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3);
        rule(owner, 0, true);
        run();
        earnings(owner).andExpect(jsonPath("$.payouts", hasSize(0))).andExpect(jsonPath("$.nextAmount").value(0.0))
                .andExpect(jsonPath("$.waiting[0].trip.state").value("TRIP_NOT_FINISHED")).andExpect(jsonPath("$.waiting[0].trip.net").value(4320.0));
        drive(id);
        run();
        earnings(owner).andExpect(jsonPath("$.payouts", hasSize(0))).andExpect(jsonPath("$.waiting[0].trip.state").value("MONEY_ON_THE_WAY"));
        deposit(id);
        earnings(owner).andExpect(jsonPath("$.waiting[0].trip.state").value("READY")).andExpect(jsonPath("$.nextAmount").value(4320.0));
        run();
        run();

        earnings(owner).andExpect(jsonPath("$.waiting", hasSize(0))).andExpect(jsonPath("$.payouts", hasSize(1)))
                .andExpect(jsonPath("$.payouts[0].customers").value(4800.0)).andExpect(jsonPath("$.payouts[0].commission").value(480.0))
                .andExpect(jsonPath("$.payouts[0].amount").value(4320.0)).andExpect(jsonPath("$.payouts[0].state").value("READY"))
                .andExpect(jsonPath("$.payouts[0].accountEndsWith").exists());
        var payout = payout(owner);
        as(owner, get("/api/v1/owner/earnings/" + payout)).andExpect(jsonPath("$.trips", hasSize(1))).andExpect(jsonPath("$.trips[0].tripId").value(trip))
                .andExpect(jsonPath("$.trips[0].from.nameEn").value("Colombo")).andExpect(jsonPath("$.trips[0].net").value(4320.0));
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        as(stranger, get("/api/v1/owner/earnings/" + payout)).andExpect(status().isNotFound());
        as(owner, get("/api/v1/admin/payouts")).andExpect(status().isForbidden());
    }

    @Test
    void theBankListHoldsEachTransferOnce() throws Exception {
        var payout = readyPayout(true);
        var files = PayoutsTest.<ResultActions>together(List.of(this::createFile, this::createFile));
        assertThat(files.stream().filter(answer -> answer.andReturn().getResponse().getStatus() == 201)).hasSize(1);
        var file = files.stream().filter(answer -> answer.andReturn().getResponse().getStatus() == 201).findFirst().orElseThrow();
        var fileId = read(file, "$.id");
        var csv = as(admin, get("/api/v1/admin/payout-files/" + fileId)).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        assertThat(csv).contains("4320.00", jdbc.sql("SELECT reference FROM payouts WHERE settlement_id = ?::uuid").param(payout).query(String.class).single());
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'PAYOUT_FILE_OPENED' AND entity_id = ?::uuid").param(fileId).query(Integer.class).single()).isEqualTo(1);
        as(owner, get("/api/v1/admin/payout-files/" + fileId)).andExpect(status().isForbidden());
        createFile().andExpect(jsonPath("$.code").value("NOTHING_TO_SEND"));

        assertThat(state(payout)).isEqualTo("SENT");
        as(admin, post("/api/v1/admin/payout-files/" + fileId + "/paid").content("{\"bankReference\": \"B-1\"}")).andExpect(status().isOk());
        assertThat(state(payout)).isEqualTo("PAID");
        assertThat(told(owner, "COMPANY")).endsWith("PAYOUT_PAID");
        as(admin, post("/api/v1/admin/payout-files/" + fileId + "/paid").content("{\"bankReference\": \"B-1\"}")).andExpect(jsonPath("$.code").value("PAYOUT_STATUS_WRONG"));
        assertThat(payable()).isZero();
    }

    @Test
    void aReturnedTransferIsSentAgainToTheNewAccount() throws Exception {
        var payout = readyPayout(true);
        createFile();
        var transfer = transfer(payout);
        as(admin, post("/api/v1/admin/payout-transfers/" + transfer + "/paid").content("{\"bankReference\": \"B-2\"}")).andExpect(jsonPath("$.payout.state").value("PAID"));
        as(admin, post("/api/v1/admin/payout-transfers/" + transfer + "/returned").content("{\"reason\": \"\"}")).andExpect(status().is4xxClientError());
        as(admin, post("/api/v1/admin/payout-transfers/" + transfer + "/returned").content("{\"reason\": \"Account closed\"}"))
                .andExpect(jsonPath("$.payout.state").value("RETURNED")).andExpect(jsonPath("$.returnedBecause").value("Account closed"));
        assertThat(payable()).isEqualTo(-4320);
        run();
        assertThat(state(payout)).isEqualTo("RETURNED");
        as(admin, post("/api/v1/admin/payouts/" + payout + "/send-again")).andExpect(status().isOk()).andExpect(jsonPath("$.payout.state").value("READY"));
        as(admin, post("/api/v1/admin/payouts/" + payout + "/send-again")).andExpect(jsonPath("$.code").value("PAYOUT_STATUS_WRONG"));
        assertThat(transfer(payout)).isNotEqualTo(transfer);
        createFile().andExpect(status().isCreated());
    }

    @Test
    void anAdminApprovesWhenTheRuleSaysSo() throws Exception {
        var payout = readyPayout(false);
        assertThat(state(payout)).isEqualTo("TO_APPROVE");
        createFile().andExpect(jsonPath("$.code").value("NOTHING_TO_SEND"));
        as(admin, post("/api/v1/admin/payouts/" + payout + "/approve")).andExpect(status().isOk()).andExpect(jsonPath("$.payout.state").value("READY"));
        as(admin, post("/api/v1/admin/payouts/" + payout + "/approve")).andExpect(jsonPath("$.code").value("PAYOUT_STATUS_WRONG"));
        createFile().andExpect(status().isCreated());
    }

    @Test
    void aSmallAmountMovesToTheNextStatement() throws Exception {
        var first = finished(owner, 4800);
        rule(owner, 5000, true);
        run();
        var small = payout(owner);
        assertThat(state(small)).isEqualTo("NEXT_TIME");
        earnings(owner).andExpect(jsonPath("$.broughtForward").value(4320.0)).andExpect(jsonPath("$.nextAmount").value(4320.0));
        // The next day.
        jdbc.sql("UPDATE settlements SET status = status WHERE id = ?::uuid").param(small).update();
        yesterday();
        var second = paid(person("PASSENGER"), secondTrip(owner, LATER.plus(3, ChronoUnit.DAYS), 4000), false, 3);
        drive(second);
        deposit(second);
        run();
        var both = payout(owner);
        assertThat(both).isNotEqualTo(small);
        earnings(owner).andExpect(jsonPath("$.payouts[0].broughtForward").value(4320.0)).andExpect(jsonPath("$.payouts[0].amount").value(7920.0))
                .andExpect(jsonPath("$.payouts[0].state").value("READY")).andExpect(jsonPath("$.broughtForward").value(0.0));
        assertThat(first).isNotEqualTo(second);
    }

    @Test
    void withoutAnApprovedAccountTheEarningsWait() throws Exception {
        finished(owner, 4800);
        daily(owner, 0, true);
        upload(owner, "/api/v1/owner/documents?type=BANK_PROOF", PNG);
        bank(owner, accountNumber()).andExpect(status().isCreated());
        var company = company(owner);
        run();
        var payout = payout(owner);
        assertThat(state(payout)).isEqualTo("NO_ACCOUNT");
        earnings(owner).andExpect(jsonPath("$.bank").doesNotExist());
        assertThatThrownBy(() -> jdbc.sql("""
                INSERT INTO payouts (settlement_id, owner_id, bank_account_id, amount, channel, reference)
                SELECT ?::uuid, owner_id, id, 4320, 'BANK_FILE', 'X' FROM owner_bank_accounts WHERE owner_id = ? LIMIT 1
                """).params(payout, company).update()).hasMessageContaining("not verified");
        decide("bank-accounts", bankAccount("PENDING"), "{\"approved\": true}").andExpect(status().isOk());
        run();
        assertThat(state(payout)).isEqualTo("READY");
    }

    @Test
    void theReceivingCompanyIsPaidForAMovedPassenger() throws Exception {
        var jana = person("PASSENGER");
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var id = paid(priya, from, false, 3);
        var own = paid(person("PASSENGER"), to, false, 5);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        rule(owner, 0, true);
        rule(jana, 0, true);
        drive(id);
        deposit(id, own);
        run();
        earnings(jana).andExpect(jsonPath("$.payouts[0].customers").value(4000.0)).andExpect(jsonPath("$.payouts[0].commission").value(400.0))
                .andExpect(jsonPath("$.payouts[0].moved").value(4000.0)).andExpect(jsonPath("$.payouts[0].amount").value(7600.0));
        as(jana, get("/api/v1/owner/earnings/" + payout(jana))).andExpect(jsonPath("$.trips", hasSize(1))).andExpect(jsonPath("$.trips[0].movedHere").value(1));
        earnings(owner).andExpect(jsonPath("$.payouts[0].amount").value(0.0)).andExpect(jsonPath("$.payouts[0].state").value("NEXT_TIME"));
        as(owner, get("/api/v1/owner/earnings/" + payout(owner))).andExpect(jsonPath("$.trips[0].tripId").value(from)).andExpect(jsonPath("$.trips[0].moved").value(-4320.0));
    }

    /** Kani's example: two of Nila's passengers travel with Jana, who has nine of its own. */
    @Test
    void theAdminSeesThatTheMoneyOfATripAddsUp() throws Exception {
        var jana = person("PASSENGER");
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var moved = paid(priya, from, false, 3, 4);
        var own = paid(person("PASSENGER"), to, false, 5, 6, 7);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        rule(owner, 0, true);
        rule(jana, 0, true);
        for (var trip : List.of(from, to)) {
            money(trip).andExpect(jsonPath("$.moved").value(1)).andExpect(jsonPath("$.customers").value(21600.0)).andExpect(jsonPath("$.companies", hasSize(2)))
                    .andExpect(jsonPath("$.companies[?(@.state == 'WAITS')].toBank").value(10800.0 + 8000.0));
        }
        drive(moved);
        deposit(moved, own);
        run();

        money(from).andExpect(jsonPath("$.commission").value(2160.0)).andExpect(jsonPath("$.differences").value(640.0)).andExpect(jsonPath("$.held").value(0.0))
                .andExpect(jsonPath("$.companies[?(@.state == 'NOTHING')].customers").value(9600.0)).andExpect(jsonPath("$.companies[?(@.state == 'NOTHING')].commission").value(960.0))
                .andExpect(jsonPath("$.companies[?(@.state == 'NOTHING')].moved").value(-8640.0)).andExpect(jsonPath("$.companies[?(@.state == 'NOTHING')].toBank").value(0.0))
                .andExpect(jsonPath("$.companies[?(@.state == 'IN_STATEMENT')].customers").value(12000.0))
                .andExpect(jsonPath("$.companies[?(@.state == 'IN_STATEMENT')].moved").value(8000.0))
                .andExpect(jsonPath("$.companies[?(@.state == 'IN_STATEMENT')].toBank").value(18800.0));
        as(owner, get("/api/v1/admin/trips/" + from + "/money")).andExpect(status().isForbidden());
        money(UUID.randomUUID().toString()).andExpect(status().isNotFound());
    }

    private ResultActions money(String trip) throws Exception {
        return as(admin, get("/api/v1/admin/trips/" + trip + "/money"));
    }

    @Test
    void theAdminSeesThePaymentsOfABookingAndWhichAreLate() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        var reference = jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
        var url = "/api/v1/admin/bookings/" + reference.toLowerCase() + "/payments";
        as(admin, get(url)).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].amount").value(4800.0)).andExpect(jsonPath("$[0].status").value("SUCCESS"))
                .andExpect(jsonPath("$[0].extraCharge").value(false)).andExpect(jsonPath("$[0].fee").doesNotExist()).andExpect(jsonPath("$[0].test").value(true));
        as(owner, get(url)).andExpect(status().isForbidden());
        as(admin, get("/api/v1/admin/deposits")).andExpect(jsonPath("$.lateAfterDays").value(7)).andExpect(late(id, false));
        var before = latePayments();
        jdbc.sql("UPDATE payments SET created_at = now() - interval '8 days' WHERE booking_id = ?::uuid").param(id).update();
        assertThat(latePayments()).isEqualTo(before + 1);
        as(admin, get("/api/v1/admin/deposits")).andExpect(late(id, true));
        deposit(id);
        assertThat(latePayments()).isEqualTo(before);
        as(admin, get(url)).andExpect(jsonPath("$[0].fee").value(100.0)).andExpect(jsonPath("$[0].depositedOn").exists());
    }

    private ResultMatcher late(String booking, boolean late) {
        return jsonPath("$.waiting[?(@.id == '" + payment(booking) + "')].late").value(late);
    }

    private int latePayments() throws Exception {
        return JsonPath.read(as(admin, get("/api/v1/admin/dashboard")).andReturn().getResponse().getContentAsString(), "$.latePayments.count");
    }

    @Test
    void afterALateCancellationTheCompanyGetsItsPart() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3);
        leavesIn(id, 300);
        as(priya, post("/api/v1/bookings/" + id + "/cancel").content("{\"refund\": 2400}")).andExpect(status().isOk());
        rule(owner, 0, true);
        deposit(id);
        run();
        earnings(owner).andExpect(jsonPath("$.payouts[0].amount").value(2160.0)).andExpect(jsonPath("$.payouts[0].commission").value(240.0));
    }

    @Test
    void aComplaintAfterThePayoutIsTakenOffTheNextOne() throws Exception {
        var id = finished(owner, 4800);
        rule(owner, 0, true);
        run();
        yesterday();
        var ticket = read(as(priya, post("/api/v1/help").content("{\"topic\": \"DRIVER_OR_VAN\", \"bookingId\": \"%s\", \"text\": \"Three hours late\"}".formatted(id))), "$.id");
        as(admin, post("/api/v1/admin/help/" + ticket + "/refund").content("{\"amount\": 4000, \"payer\": \"COMPANY\"}")).andExpect(status().isOk());
        run("Refunds.send");
        earnings(owner).andExpect(jsonPath("$.nextAmount").value(-4000.0)).andExpect(jsonPath("$.waiting[0].trip.complaints").value(4000.0))
                .andExpect(jsonPath("$.waiting[0].trip.net").value(-4000.0));
        run();
        earnings(owner).andExpect(jsonPath("$.payouts[0].state").value("NEXT_TIME")).andExpect(jsonPath("$.payouts[0].amount").value(-4000.0))
                .andExpect(jsonPath("$.payouts[1].amount").value(4320.0)).andExpect(jsonPath("$.nextAmount").value(-4000.0));
        assertThat(payable()).isEqualTo(-320);
    }

    @Test
    void aDepositMustAddUp() throws Exception {
        var id = paid(priya, trip(owner, LATER, 4800, true, "Colombo", "Jaffna"), false, 3);
        var payment = payment(id);
        var body = "{\"reference\": \"%s\", \"receivedOn\": \"%s\", \"paymentIds\": [\"%s\"], \"fee\": %s, \"refunds\": 0, \"arrived\": %s}";
        var today = LocalDate.now(ZONE);
        var name = "D-" + UUID.randomUUID();
        as(admin, get("/api/v1/admin/deposits")).andExpect(jsonPath("$.waiting[?(@.id == '%s')].amount".formatted(payment)).value(4800.0));
        add(body.formatted(name, today, payment, 140, 4800)).andExpect(jsonPath("$.code").value("DEPOSIT_DOES_NOT_ADD_UP"));
        add(body.formatted(name, today, payment, 140, 4660)).andExpect(status().isCreated()).andExpect(jsonPath("$.payments").value(1));
        add(body.formatted(name + "x", today, payment, 140, 4660)).andExpect(jsonPath("$.code").value("DEPOSIT_PAYMENTS_CHANGED"));
        var other = payment(paid(person("PASSENGER"), secondTrip(owner, LATER.plus(2, ChronoUnit.DAYS), 4000), false, 3));
        add(body.formatted(name, today, other, 0, 4000)).andExpect(jsonPath("$.code").value("DEPOSIT_KNOWN"));
        as(owner, get("/api/v1/admin/deposits")).andExpect(status().isForbidden());
        assertThat(jdbc.sql("SELECT gateway_fee FROM payments WHERE id = ?::uuid").param(payment).query(BigDecimal.class).single()).isEqualByComparingTo("140");
    }

    @Test
    void theDatabaseKeepsStatementsAsTheyAre() throws Exception {
        var payout = readyPayout(true);
        for (var change : List.of("UPDATE settlements SET customer_amount = 1 WHERE id = ?::uuid", "DELETE FROM settlements WHERE id = ?::uuid",
                "UPDATE commissions SET settlement_id = NULL WHERE settlement_id = ?::uuid", "UPDATE commissions SET provider_net = 1 WHERE settlement_id = ?::uuid",
                "UPDATE payouts SET amount = 1 WHERE settlement_id = ?::uuid", "UPDATE settlements SET status = 'PAID', paid_at = now() WHERE id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(payout).update()).as(change).isInstanceOf(org.springframework.dao.DataAccessException.class);
        }
        var open = paid(priya, secondTrip(owner, LATER.plus(2, ChronoUnit.DAYS), 4000), false, 3);
        assertThatThrownBy(() -> jdbc.sql("UPDATE commissions SET settlement_id = ?::uuid WHERE booking_id = ?::uuid").params(payout, open).update())
                .isInstanceOf(org.springframework.dao.DataAccessException.class);
    }

    // ---- steps

    private String readyPayout(boolean automatic) throws Exception {
        finished(owner, 4800);
        rule(owner, 0, automatic);
        // Transfers of other tests must not be in the list of this one.
        jdbc.sql("UPDATE payouts SET status = 'RETURNED', failure_reason = 'Test' WHERE status = 'CREATED'").update();
        run();
        return payout(owner);
    }

    private String finished(Person company, int price) throws Exception {
        var id = paid(priya, trip(company, LATER, price, true, "Colombo", "Jaffna"), false, 3);
        drive(id);
        deposit(id);
        return id;
    }

    private void deposit(String... bookings) throws Exception {
        var ids = List.of(bookings).stream().map(this::payment).toList();
        var total = jdbc.sql("SELECT sum(amount) FROM payments WHERE id::text IN (:ids)").param("ids", ids).query(BigDecimal.class).single();
        add("{\"reference\": \"D-%s\", \"receivedOn\": \"%s\", \"paymentIds\": [\"%s\"], \"fee\": 100, \"refunds\": 0, \"arrived\": %s}".formatted(
                UUID.randomUUID(), LocalDate.now(ZONE).minusDays(1), String.join("\",\"", ids), total.subtract(BigDecimal.valueOf(100)))).andExpect(status().isCreated());
    }

    private ResultActions add(String body) throws Exception {
        return as(admin, post("/api/v1/admin/deposits").content(body));
    }

    private String payment(String booking) {
        return jdbc.sql("SELECT id::text FROM payments WHERE booking_id = ?::uuid AND status IN ('SUCCESS','REFUND_PENDING')").param(booking).query(String.class).single();
    }

    /** This company has an approved account and is paid every day. */
    private void rule(Person company, int minimum, boolean automatic) throws Exception {
        upload(company, "/api/v1/owner/documents?type=BANK_PROOF", PNG);
        bank(company, accountNumber()).andExpect(status().isCreated());
        var account = jdbc.sql("SELECT id::text FROM owner_bank_accounts WHERE owner_id = ?").param(company(company)).query(String.class).single();
        decide("bank-accounts", account, "{\"approved\": true}").andExpect(status().isOk());
        daily(company, minimum, automatic);
    }

    @Test
    void daysAreThoseOfSriLanka(@Autowired ValidatorFactory validation) {
        assertThat(validation.getClockProvider().getClock().getZone()).isEqualTo(ZONE);
    }

    private void daily(Person company, int minimum, boolean automatic) {
        jdbc.sql("""
                INSERT INTO business_rules (rule_key, owner_id, value, effective, reason) VALUES ('PAYOUT', ?,
                  jsonb_build_object('frequency', 'DAILY', 'minimumAmount', ?::int, 'hoursAfterTrip', 0, 'automatic', ?::boolean), tstzrange(now(), NULL), 'Test')
                """).params(company(company), minimum, automatic).update();
    }

    /** Runs again even when today was done already. */
    private void run() {
        jdbc.sql("DELETE FROM payout_runs").update();
        run("Payouts.run");
    }

    /** Moves the statements of this test one day back, past the protection of the database. */
    private void yesterday() {
        jdbc.sql("ALTER TABLE settlements DISABLE TRIGGER settlement_protected").update();
        jdbc.sql("UPDATE settlements SET period = daterange(lower(period) - 1, upper(period) - 1), payout_on = payout_on - 1 WHERE owner_id = ?").param(company(owner)).update();
        jdbc.sql("ALTER TABLE settlements ENABLE TRIGGER settlement_protected").update();
    }

    private UUID company(Person person) {
        return jdbc.sql("SELECT id FROM owners WHERE user_id = ?").param(person.id()).query(UUID.class).single();
    }

    private ResultActions earnings(Person company) throws Exception {
        return as(company, get("/api/v1/owner/earnings")).andExpect(status().isOk());
    }

    private String payout(Person company) throws Exception {
        return read(earnings(company), "$.payouts[0].id");
    }

    private String state(String payout) throws Exception {
        return read(as(admin, get("/api/v1/admin/payouts/" + payout)).andExpect(status().isOk()), "$.payout.state");
    }

    private String transfer(String payout) {
        return jdbc.sql("SELECT id::text FROM payouts WHERE settlement_id = ?::uuid AND status <> 'RETURNED'").param(payout).query(String.class).single();
    }

    private ResultActions createFile() throws Exception {
        return as(admin, post("/api/v1/admin/payout-files"));
    }

    /** What the platform owes this company in the ledger. */
    private int payable() {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE account = 'OWNER_PAYABLE' AND owner_id = ?").param(company(owner)).query(Integer.class).single();
    }
}
