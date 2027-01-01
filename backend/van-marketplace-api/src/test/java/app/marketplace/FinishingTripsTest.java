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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** The driver starts and finishes the trip. After that the bookings are final and the price difference is given out. */
class FinishingTripsTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);
    private static final String SHARED = "{\"method\": \"SHARE\", \"platformPercent\": 50, \"firstCompanyPercent\": 50}";
    private static final String EACH_TIME = "{\"method\": \"EACH_TIME\"}";

    private Person priya;

    @BeforeEach
    void aPassenger() {
        priya = person("PASSENGER");
    }

    // ---- starting and finishing

    @Test
    void theDriverStartsAndFinishesTheTrip() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3, 4);
        var driver = driverOf(trip);
        as(driver, get("/api/v1/driver/trips")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].bookedSeats").value(2))
                .andExpect(jsonPath("$[0].acknowledged").value(false)).andExpect(jsonPath("$[0].seatPrice").doesNotExist());
        run(driver, trip, "acknowledge").andExpect(status().isOk()).andExpect(jsonPath("$.acknowledged").value(true));
        release("VAN", trip).andExpect(status().isOk());
        as(driver, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].phone").value("+94775550142"))
                .andExpect(jsonPath("$[0].fare").doesNotExist()).andExpect(jsonPath("$[0].companyGets").doesNotExist());

        run(driver, trip, "start").andExpect(jsonPath("$.code").value("TOO_EARLY_TO_START"));
        run(driver, trip, "complete").andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        leavesIn(id, 30);
        run(driver, trip, "start").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_PROGRESS")).andExpect(jsonPath("$.startedAt").exists());
        run(driver, trip, "start").andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        run(driver, trip, "complete").andExpect(jsonPath("$.code").value("TOO_EARLY_TO_FINISH"));
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.cancellation").doesNotExist());
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"x\", \"refundPassengers\": true}")).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));

        leavesIn(id, -1);
        run(driver, trip, "complete").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("COMPLETED")).andExpect(jsonPath("$.completedAt").exists());
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("COMPLETED"));
        as(driver, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].phone").doesNotExist());
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT string_agg(action || ' ' || actor_role, ', ' ORDER BY id) FROM audit_logs WHERE entity_id = ?::uuid AND action IN ('START','COMPLETE')")
                .param(trip).query(String.class).single()).isEqualTo("START DRIVER, COMPLETE DRIVER");
    }

    @Test
    void nobodyElseMayTouchTheTrip() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        leavesIn(paid(priya, trip, false, 3), 30);
        var other = person("PASSENGER");
        var otherDriver = driverOf(trip(other, LATER, 4800, true, "Colombo", "Jaffna"));
        for (var stranger : List.of(otherDriver, priya)) {
            run(stranger, trip, "start").andExpect(status().isNotFound());
            as(stranger, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(status().isNotFound());
        }
        as(other, post("/api/v1/trips/" + trip + "/start")).andExpect(status().isNotFound());
        assertThat(tripStatus(trip)).isEqualTo("PUBLISHED");
    }

    @Test
    void theCompanyCanDoItForTheDriverEvenLate() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(priya, trip, false, 3);
        leavesIn(id, -3000);
        as(owner, post("/api/v1/trips/" + trip + "/start")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_PROGRESS"));
        as(owner, post("/api/v1/trips/" + trip + "/complete")).andExpect(status().isOk()).andExpect(jsonPath("$.completedAt").exists());
        as(priya, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("COMPLETED"));
    }

    @Test
    void anEmptyTripAndASuspendedDriverDoNotStart() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        jdbc.sql("UPDATE trips SET departs_at = now(), arrives_at = now() + interval '8 hours', occupied = tstzrange(now(), now() + interval '9 hours') WHERE id = ?::uuid")
                .param(trip).update();
        as(owner, post("/api/v1/trips/" + trip + "/start")).andExpect(jsonPath("$.code").value("TRIP_HAS_NO_PASSENGERS"));

        var second = trip(person("PASSENGER"), LATER, 4800, true, "Colombo", "Jaffna");
        var driver = driverOf(second);
        leavesIn(paid(priya, second, false, 3), 30);
        jdbc.sql("UPDATE drivers SET account_status = 'SUSPENDED' WHERE user_id = ?").param(driver.id()).update();
        run(driver, second, "start").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("TRIP_CANNOT_START"));
        assertThat(tripStatus(second)).isEqualTo("PUBLISHED");
    }

    @Test
    void twoFinishesAtOnceCountOnce() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        leavesIn(paid(priya, trip, false, 3), -1);
        var driver = driverOf(trip);
        run(driver, trip, "start").andExpect(status().isOk());
        var answers = together(List.of(() -> run(driver, trip, "complete").andReturn().getResponse().getStatus(),
                () -> as(owner, post("/api/v1/trips/" + trip + "/complete")).andReturn().getResponse().getStatus()));
        assertThat(answers).containsExactlyInAnyOrder(200, 409);
    }

    // ---- the price difference

    @Test
    void thePlatformGetsTheDifferenceAfterTheTrip() throws Exception {
        var id = moved(null);
        difference(id).andExpect(jsonPath(one(id, "state")).value("TRIP_NOT_FINISHED")).andExpect(jsonPath(one(id, "difference")).value(320.0))
                .andExpect(jsonPath(one(id, "platformInTotal")).value(480.0));
        assertMoney(id, "480 320 0");
        finish(id);
        assertMoney(id, "480 0 320");
        difference(id).andExpect(jsonPath(one(id, "state")).value("GIVEN_OUT")).andExpect(jsonPath(one(id, "platformInTotal")).value(800.0))
                .andExpect(jsonPath(one(id, "newCompanyGets")).value(4000.0)).andExpect(jsonPath(one(id, "firstCompanyGets")).value(0.0));
        assertThat(account(id, "DIFFERENCE_HELD")).isZero();
        assertThat(account(id, "PLATFORM_DIFFERENCE")).isEqualTo(-320);
        decide(id, 50).andExpect(jsonPath("$.code").value("NOTHING_TO_DECIDE"));
    }

    @Test
    void theFirstCompanyGetsItsShare() throws Exception {
        var id = moved(SHARED);
        finish(id);
        assertMoney(id, "480 0 160");
        difference(id).andExpect(jsonPath(one(id, "firstCompanyGets")).value(160.0));
        assertThat(earns(id, owner)).isEqualTo(160);
    }

    @Test
    void anAdminDecidesOnceAndOnlyAfterTheTrip() throws Exception {
        var id = moved(EACH_TIME);
        decide(id, 100).andExpect(jsonPath("$.code").value("NOTHING_TO_DECIDE"));
        finish(id);
        assertMoney(id, "480 320 0");
        difference(id).andExpect(jsonPath(one(id, "state")).value("DECISION_NEEDED"));
        as(owner, post("/api/v1/admin/price-differences/" + id + "/decision").content("{\"platformPercent\": 0, \"reason\": \"x\"}")).andExpect(status().isForbidden());
        decide(id, 101).andExpect(status().is4xxClientError());
        decide(id, 25).andExpect(status().isOk()).andExpect(jsonPath("$.platformGets").value(80.0)).andExpect(jsonPath("$.firstCompanyGets").value(240.0));
        decide(id, 25).andExpect(jsonPath("$.code").value("NOTHING_TO_DECIDE"));
        assertMoney(id, "480 0 80");
        assertThat(earns(id, owner)).isEqualTo(240);
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'DIFFERENCE_DECIDED' AND entity_id = ?::uuid").param(id).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void aLateCancellationSharesWhatIsLeftWhenTheTripIsOver() throws Exception {
        var id = moved(null);
        as(priya, post("/api/v1/bookings/" + id + "/move/accept")).andExpect(status().isOk());
        paid(person("PASSENGER"), tripOf(id), false, 9);
        leavesIn(id, 300);
        as(priya, post("/api/v1/bookings/" + id + "/cancel").content("{\"refund\": 2400}")).andExpect(status().isOk());
        assertMoney(id, "240 160 0");
        finish(id);
        assertMoney(id, "240 0 160");
        difference(id).andExpect(jsonPath(one(id, "difference")).value(160.0)).andExpect(jsonPath(one(id, "newCompanyGets")).value(2000.0));
    }

    @Test
    void theDatabaseRefusesToGiveItOutEarlyOrOtherwise() throws Exception {
        var id = moved(null);
        var out = """
                WITH m AS (SELECT m.id, t.difference_rule_id, b.id AS booking, b.commission_rule_id FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id
                           JOIN bookings b ON b.id = m.booking_id WHERE b.id = ?::uuid),
                     a AS (INSERT INTO commissions (booking_id, entry, booking_transfer_id, rule_id, held_amount) SELECT booking, 'DIFFERENCE', id, commission_rule_id, -320 FROM m)
                INSERT INTO commissions (booking_id, entry, booking_transfer_id, rule_id, platform_amount) SELECT booking, 'DIFFERENCE_SHARE', id, difference_rule_id, %d FROM m
                """;
        assertThatThrownBy(() -> jdbc.sql(out.formatted(320)).param(id).update()).isInstanceOf(DataAccessException.class).hasMessageContaining("until the trip is finished");
        var decision = "INSERT INTO difference_decisions (booking_transfer_id, platform_percent, decided_by, reason) SELECT id, 0, ?, 'x' FROM booking_transfers WHERE booking_id = ?::uuid";
        assertThatThrownBy(() -> jdbc.sql(decision).params(admin.id(), id).update()).hasMessageContaining("the policy already decides");
        assertThatThrownBy(() -> jdbc.sql("UPDATE trips SET status = 'COMPLETED' WHERE id = ?::uuid").param(tripOf(id)).update()).isInstanceOf(DataAccessException.class);
    }

    // ---- steps

    /** Priya paid 4,800 to one company and was moved to another that charges 4,000. */
    private String moved(String policy) throws Exception {
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        if (policy != null) {
            jdbc.sql("""
                    INSERT INTO business_rules (rule_key, owner_id, value, effective, reason)
                    SELECT 'TRANSFER_DIFFERENCE', owner_id, ?::jsonb, tstzrange(now(), NULL), 'Test' FROM trips WHERE id = ?::uuid
                    """).params(policy, from).update();
        }
        var to = trip(person("PASSENGER"), LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var id = paid(priya, from, false, 3);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        return id;
    }

    private void finish(String booking) throws Exception {
        leavesIn(booking, -1);
        var trip = tripOf(booking);
        run(driverOf(trip), trip, "start").andExpect(status().isOk());
        run(driverOf(trip), trip, "complete").andExpect(status().isOk());
    }

    private ResultActions run(Person person, String trip, String step) throws Exception {
        return as(person, post("/api/v1/driver/trips/" + trip + "/" + step));
    }

    private ResultActions decide(String booking, int percent) throws Exception {
        return as(admin, post("/api/v1/admin/price-differences/" + booking + "/decision").content("{\"platformPercent\": %d, \"reason\": \"Agreed by phone\"}".formatted(percent)));
    }

    private ResultActions difference(String booking) throws Exception {
        return as(admin, get("/api/v1/admin/price-differences")).andExpect(status().isOk());
    }

    private static String one(String booking, String field) {
        return "$[?(@.bookingId == '%s')].%s".formatted(booking, field);
    }

    /** Commission, held difference and part of the platform. */
    private void assertMoney(String booking, String expected) {
        assertThat(jdbc.sql("SELECT concat_ws(' ', sum(commission_amount)::int, sum(held_amount)::int, sum(platform_amount)::int) FROM commissions WHERE booking_id = ?::uuid")
                .param(booking).query(String.class).single()).isEqualTo(expected);
    }

    private int earns(String booking, Person company) {
        return jdbc.sql("SELECT sum(provider_net)::int FROM commissions WHERE booking_id = ?::uuid AND owner_id = (SELECT id FROM owners WHERE user_id = ?)")
                .params(booking, company.id()).query(Integer.class).single();
    }

    private int account(String booking, String account) {
        return jdbc.sql("SELECT coalesce(sum(amount), 0)::int FROM ledger_entries WHERE booking_id = ?::uuid AND account = ?").params(booking, account).query(Integer.class).single();
    }

    private String tripOf(String booking) {
        return jdbc.sql("SELECT trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
