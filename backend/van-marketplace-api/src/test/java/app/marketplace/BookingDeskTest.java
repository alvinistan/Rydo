package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasItems;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** An admin finds a passenger by the mobile or identity card number, and holds, moves, cancels and refunds the bookings. */
class BookingDeskTest extends TravelSteps {

    private static final Instant FIRST = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(5, ChronoUnit.DAYS);

    private Person priya;
    private Person jana;
    private String trip;

    @BeforeEach
    void aTrip() throws Exception {
        priya = person("PASSENGER");
        jana = person("PASSENGER");
        trip = trip(owner, FIRST, 4800, true, "Colombo", "Jaffna");
    }

    @AfterEach
    void theBooksBalance() {
        assertThat(jdbc.sql("SELECT count(*) FROM (SELECT 1 FROM ledger_entries GROUP BY transaction_id HAVING sum(amount) <> 0) x").query(Integer.class).single()).isZero();
    }

    // ---- finding people

    @Test
    void aPersonIsFoundByTheWholeMobileNumberOnly() throws Exception {
        var number = priya.phone().substring(3);
        for (var typed : new String[] {priya.phone(), "0" + number, "94" + number, "0" + number.substring(0, 2) + " " + number.substring(2)}) {
            search("PHONE", typed).andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].id").value(priya.id().toString()));
        }
        search("PHONE", number.substring(0, 5)).andExpect(jsonPath("$.code").value("PHONE_WRONG"));
        assertThat(acts("PERSON_SEARCHED", priya.id().toString())).isEqualTo(4);
        as(priya, post("/api/v1/admin/people/search").content("{\"by\": \"PHONE\", \"number\": \"" + jana.phone() + "\"}")).andExpect(status().isForbidden());
    }

    @Test
    void theIdentityCardNumberIsSealedAndFoundInBothForms() throws Exception {
        var serial = "%03d".formatted(ThreadLocalRandom.current().nextInt(1000));
        var old = "85623" + serial + "7V";
        as(priya, put("/api/v1/me/nic").content("{\"nic\": \"85623" + serial + "7 v\"}")).andExpect(status().isOk()).andExpect(jsonPath("$.nicEnding").value(old.substring(6)));
        as(priya, get("/api/v1/me")).andExpect(jsonPath("$.nicEnding").value(old.substring(6)));
        search("NIC", old).andExpect(jsonPath("$[*].id", hasItems(priya.id().toString()))).andExpect(jsonPath("$[0].nicEnding").value(old.substring(6)));
        search("NIC", "19856230" + serial + "7").andExpect(jsonPath("$[*].id", hasItems(priya.id().toString())));
        assertThat(jdbc.sql("SELECT row_to_json(u)::text FROM users u WHERE id = ?").param(priya.id()).query(String.class).single()).doesNotContain(old.substring(0, 9));
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE after_state::text LIKE ?").param("%" + old.substring(0, 9) + "%").query(Integer.class).single()).isZero();

        for (var wrong : new String[] {"123", "859993337V", "198500012345", "856231237A"}) {
            as(priya, put("/api/v1/me/nic").content("{\"nic\": \"" + wrong + "\"}")).andExpect(jsonPath("$.code").value("NIC_WRONG"));
        }
        as(priya, delete("/api/v1/me/nic")).andExpect(jsonPath("$.nicEnding").doesNotExist());
        search("NIC", old).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(priya.id()), hasSize(0)));
    }

    // ---- bookings

    @Test
    void everyLookAndChangeIsRecordedWithTheAdmin() throws Exception {
        var id = paid(priya, trip, false, 3);
        var reference = reference(id);
        as(admin, get("/api/v1/admin/people/" + priya.id() + "/bookings")).andExpect(status().isOk()).andExpect(jsonPath("$.bookings", hasSize(1)))
                .andExpect(jsonPath("$.bookings[0].reference").value(reference)).andExpect(jsonPath("$.bookings[0].current").value(true)).andExpect(jsonPath("$.bookings[0].fare").value(4800.0));
        open(reference).andExpect(jsonPath("$.passenger.phone").value(priya.phone())).andExpect(jsonPath("$.booking.cancellation.percent").value(100));
        as(admin, get("/api/v1/admin/bookings/" + reference + "/payments")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].status").value("SUCCESS"));
        assertThat(acts("BOOKINGS_SEEN", priya.id().toString())).isOne();
        assertThat(acts("BOOKING_OPENED", id)).isOne();

        desk(reference, "cancel", "{\"byPolicy\": true, \"refund\": 4800, \"reason\": \" \"}").andExpect(status().isBadRequest());
        desk(reference, "cancel", "{\"byPolicy\": true, \"refund\": 4000, \"reason\": \"Ill\"}").andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        desk(reference, "cancel", "{\"byPolicy\": false, \"refund\": 4801, \"reason\": \"Ill\"}").andExpect(jsonPath("$.code").value("REFUND_TOO_MUCH"));
        desk(reference, "cancel", "{\"byPolicy\": false, \"refund\": 3000, \"reason\": \"Asked by phone\"}").andExpect(status().isNoContent());
        as(admin, get("/api/v1/admin/bookings/" + reference + "/refunds")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].amount").value(3000.0))
                .andExpect(jsonPath("$[0].reason").value("TEAM_CANCELLED"));
        as(admin, get("/api/v1/admin/audit-log?text=" + reference)).andExpect(jsonPath("$.entries[?(@.action == 'BOOKING_CANCELLED')].reason", contains("Asked by phone")))
                .andExpect(jsonPath("$.entries[?(@.action == 'BOOKING_CANCELLED')].actor", hasSize(1)));
        desk(reference, "cancel", "{\"byPolicy\": false, \"refund\": 1, \"reason\": \"Again\"}").andExpect(jsonPath("$.code").value("BOOKING_STATUS_WRONG"));
        as(admin, get("/api/v1/admin/people/" + priya.id() + "/bookings")).andExpect(jsonPath("$.bookings[0].current").value(false));
    }

    @Test
    void anAdminMovesSeatsAndTheyWaitForTheRestOfTheMoney() throws Exception {
        var id = paid(priya, trip, false, 3);
        var reference = reference(id);
        var dear = trip(jana, FIRST.plus(7, ChronoUnit.DAYS), 5500, true, "Colombo", "Jaffna");
        as(admin, get("/api/v1/admin/bookings/" + reference + "/change/trips?date=" + FIRST.plus(7, ChronoUnit.DAYS).atZone(ZONE).toLocalDate()))
                .andExpect(jsonPath("$.trips[?(@.tripId == '%s')].toPay".formatted(dear), contains(700.0)));
        desk(reference, "change", "{\"tripId\": \"" + dear + "\", \"price\": 5500, \"reason\": \"Asked by phone\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.due").value(700.0));
        open(reference).andExpect(jsonPath("$.booking.status").value("CONFIRMED"));
        assertThat(acts("BOOKING_MOVED", id)).isOne();
    }

    @Test
    void anAdminHoldsATicketUsesATokenAndPaysOneOut() throws Exception {
        var id = paid(priya, trip, false, 3);
        String token = read(desk(reference(id), "hold", "{\"reason\": \"Ill\"}").andExpect(status().isOk()), "$.token");
        as(admin, get("/api/v1/admin/ticket-holds")).andExpect(jsonPath("$[?(@.hold.token == '%s')].passenger.phone".formatted(token), contains(priya.phone())))
                .andExpect(jsonPath("$[?(@.hold.token == '%s')].refund".formatted(token), contains(4800.0)));
        as(admin, get("/api/v1/admin/people/" + priya.id() + "/bookings")).andExpect(jsonPath("$.bookings[0].held").value(true)).andExpect(jsonPath("$.bookings[0].current").value(true));
        var other = trip(jana, FIRST.plus(7, ChronoUnit.DAYS), 4800, true, "Colombo", "Jaffna");
        as(admin, post("/api/v1/admin/ticket-holds/" + token + "/use").content("{\"tripId\": \"" + other + "\", \"price\": 4800, \"reason\": \"Well again\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"));
        assertThat(acts("TOKEN_USED", id)).isOne();

        var second = paid(jana, trip, false, 4);
        String unused = read(desk(reference(second), "hold", "{\"reason\": \"Ill\"}"), "$.token");
        as(admin, post("/api/v1/admin/ticket-holds/" + unused + "/refund").content("{\"byPolicy\": true, \"refund\": 4800, \"reason\": \"Does not travel\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("REFUNDED"));
        as(admin, get("/api/v1/admin/bookings/" + reference(second) + "/refunds")).andExpect(jsonPath("$[0].reason").value("TOKEN_REFUNDED"));
        assertThat(acts("TOKEN_REFUNDED", second)).isOne();
    }

    // ----

    private ResultActions search(String by, String number) throws Exception {
        return as(admin, post("/api/v1/admin/people/search").content("{\"by\": \"%s\", \"number\": \"%s\"}".formatted(by, number)));
    }

    private ResultActions open(String reference) throws Exception {
        return as(admin, get("/api/v1/admin/bookings/" + reference)).andExpect(status().isOk());
    }

    private ResultActions desk(String reference, String what, String body) throws Exception {
        return as(admin, post("/api/v1/admin/bookings/" + reference + "/" + what).content(body));
    }

    private String reference(String id) {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single();
    }

    private int acts(String action, String entity) {
        return jdbc.sql("SELECT count(*)::int FROM audit_logs WHERE action = ? AND entity_id = ?::uuid AND actor_id = ?").params(action, entity, admin.id()).query(Integer.class).single();
    }
}
