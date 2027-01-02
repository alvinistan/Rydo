package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.concurrent.Callable;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** The company and the driver of a van see who travels only after a release. */
class PassengerPrivacyTest extends TravelSteps {

    private static final String ADMIN = "/api/v1/admin/passenger-releases";
    private static final Instant LATER = Instant.now().plus(Duration.ofDays(3));

    private Person owner;
    private Person priya;
    private String trip;

    @BeforeEach
    void aTrip() throws Exception {
        owner = person("PASSENGER");
        priya = person("PASSENGER");
        trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
    }

    @AfterEach
    void asBefore() throws Exception {
        settings(true, 4).andExpect(status().isOk());
    }

    @Test
    void beforeTheReleaseThereAreOnlyNumbers() throws Exception {
        var driver = driverOf(trip);
        paid(priya, trip, true, 7);
        paid(priya, trip, false, 3, 4);
        as(priya, post("/api/v1/bookings").header("Idempotency-Key", java.util.UUID.randomUUID().toString()).content(body(trip, false, 5).replace("MALE", "UNDISCLOSED"))).andExpect(status().isCreated());
        for (var path : List.of("/api/v1/trips/", "/api/v1/driver/trips/")) {
            var person = path.contains("driver") ? driver : owner;
            // Who is still paying does not count.
            as(person, get(path + trip + "/passenger-summary")).andExpect(status().isOk()).andExpect(jsonPath("$.bookings").value(2)).andExpect(jsonPath("$.seats").value(3))
                    .andExpect(jsonPath("$.passengers").value(3)).andExpect(jsonPath("$.women").value(1)).andExpect(jsonPath("$.men").value(2)).andExpect(jsonPath("$.notStated").value(0))
                    .andExpect(jsonPath("$.status").value("SCHEDULED")).andExpect(jsonPath("$.shown").value(false)).andExpect(jsonPath("$.releasesAt").exists());
            as(person, get(path + trip + "/passengers")).andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(0)));
        }
        for (var path : List.of("/api/v1/trips/" + trip + "/transfers", "/api/v1/owner/bookings", "/api/v1/trips/" + trip + "/cash", "/api/v1/trips/" + trip)) {
            var answer = as(owner, get(path));
            secret(answer);
            assertThat(answer.andReturn().getResponse().getContentAsString()).doesNotContain(references());
        }
        assertThat(heard(driver)).doesNotContain(references());
        // On the road the seats and booking numbers are needed, and still nobody has a name.
        leavesInMinutes(20);
        as(driver, post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
        for (var path : List.of("/api/v1/trips/", "/api/v1/driver/trips/")) {
            secret(as(path.contains("driver") ? driver : owner, get(path + trip + "/passengers")).andExpect(jsonPath("$", hasSize(3))).andExpect(jsonPath("$[0].pickup").doesNotExist()));
        }
        assertThat(heard(driver)).doesNotContain("Test Passenger", "775550142");
    }

    /** What the company and the driver were told. */
    private String heard(Person driver) {
        return jdbc.sql("SELECT string_agg(n::text, ' ') FROM notifications n WHERE user_id IN (?, ?)").params(owner.id(), driver.id()).query(String.class).single();
    }

    private String[] references() {
        return jdbc.sql("SELECT reference FROM bookings WHERE trip_id = ?::uuid").param(trip).query(String.class).list().toArray(String[]::new);
    }

    @Test
    void anAdminReleasesOneTrip() throws Exception {
        var driver = driverOf(trip);
        var other = trip(person("PASSENGER"), LATER, 4800, true, "Colombo", "Jaffna");
        paid(priya, other, false, 3);
        release("VAN", trip).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("NO_PASSENGERS"));
        paid(priya, trip, false, 3);
        for (var stranger : List.of(owner, driver, priya)) {
            as(stranger, post(ADMIN + "/VAN/trips/" + trip)).andExpect(status().isForbidden());
            as(stranger, put(ADMIN + "/settings").content("{\"automatic\": true, \"hoursBefore\": 100}")).andExpect(status().isForbidden());
            as(stranger, get(ADMIN + "/VAN/trips")).andExpect(status().isForbidden());
        }
        release("VAN", trip).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("MANUALLY_RELEASED")).andExpect(jsonPath("$.releasedBy").value("Test Person"))
                .andExpect(jsonPath("$.releasedAt").exists()).andExpect(jsonPath("$.men").value(1));
        release("VAN", trip).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("ALREADY_RELEASED"));

        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").value("Test Passenger")).andExpect(jsonPath("$[0].phone").value("+94775550142"))
                .andExpect(jsonPath("$[0].pickup.place.nameEn").value("Colombo"));
        as(driver, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").value("Test Passenger"));
        as(owner, get("/api/v1/owner/bookings")).andExpect(jsonPath("$.bookings[0].passenger").value("Test Passenger")).andExpect(jsonPath("$.bookings[0].reference").exists());
        // Nobody else sees them, and the other trip stays closed.
        for (var stranger : List.of(driverOf(other), priya)) {
            as(stranger, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(status().isNotFound());
            as(stranger, get("/api/v1/driver/trips/" + trip + "/passenger-summary")).andExpect(status().isNotFound());
            as(stranger, get("/api/v1/trips/" + trip + "/passengers")).andExpect(status().is4xxClientError());
            as(stranger, get("/api/v1/trips/" + trip + "/passenger-summary")).andExpect(status().is4xxClientError());
        }
        as(driverOf(other), get("/api/v1/driver/trips/" + other + "/passengers")).andExpect(jsonPath("$", hasSize(0)));

        assertThat(told(owner, "COMPANY")).endsWith("PASSENGERS_RELEASED");
        assertThat(told(driver, "DRIVER")).endsWith("PASSENGERS_RELEASED");
        assertThat(jdbc.sql("SELECT actor_id::text || ' ' || actor_role || ' ' || (after_state->>'method') FROM audit_logs WHERE action = 'PASSENGERS_RELEASED' AND entity_id = ?::uuid").param(trip)
                .query(String.class).single()).isEqualTo(admin.id() + " ADMIN MANUAL");
        as(admin, get(ADMIN + "/history")).andExpect(jsonPath("$.releases[0].tripId").value(trip)).andExpect(jsonPath("$.releases[0].releasedBy").value("Test Person"));
        for (var change : List.of("UPDATE passenger_releases SET released_at = now() WHERE trip_id = ?::uuid", "DELETE FROM passenger_releases WHERE trip_id = ?::uuid")) {
            assertThatThrownBy(() -> jdbc.sql(change).param(trip).update()).isInstanceOf(DataAccessException.class);
        }

        // Somebody who books later is there at once, and who cancels is gone.
        var late = person("PASSENGER");
        var booking = paid(late, trip, true, 7);
        as(driver, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(2)));
        as(late, post("/api/v1/bookings/" + booking + "/cancel").content("{\"refund\": 3840}")).andExpect(status().isOk());
        as(driver, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(1)));
        as(driver, get("/api/v1/driver/trips/" + trip + "/passenger-summary")).andExpect(jsonPath("$.women").value(0)).andExpect(jsonPath("$.men").value(1)).andExpect(jsonPath("$.shown").value(true));
    }

    @Test
    void theClockReleasesFourHoursBefore() throws Exception {
        paid(priya, trip, false, 3);
        leavesInMinutes(4 * 60 + 5);
        run("releaseDue");
        now("SCHEDULED");
        // The departure moves, and the release moves with it.
        leavesInMinutes(4 * 60 - 5);
        settings(false, 4);
        run("releaseDue");
        now("NOT_RELEASED");
        settings(true, 2);
        run("releaseDue");
        now("SCHEDULED");
        settings(true, 4);
        together(List.<Callable<Void>>of(() -> due(), () -> due(), () -> due()));
        now("AUTOMATICALLY_RELEASED");
        assertThat(told(owner, "COMPANY").stream().filter("PASSENGERS_RELEASED"::equals)).hasSize(1);
        assertThat(jdbc.sql("SELECT actor_role || ' ' || (actor_id IS NULL) || ' ' || (after_state->>'method') FROM audit_logs WHERE action = 'PASSENGERS_RELEASED' AND entity_id = ?::uuid").param(trip)
                .query(String.class).single()).isEqualTo("SYSTEM true AUTOMATIC");
        release("VAN", trip).andExpect(jsonPath("$.code").value("ALREADY_RELEASED"));
        as(admin, get(ADMIN + "/history")).andExpect(jsonPath("$.changes[0].hoursBefore").value(4)).andExpect(jsonPath("$.changes[0].by").value("Test Person"));
        // What was released stays released when the trip is postponed.
        leavesInMinutes(600);
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").exists());
        for (var wrong : List.of("0", "169", "null")) {
            as(admin, put(ADMIN + "/settings").content("{\"automatic\": true, \"hoursBefore\": " + wrong + "}")).andExpect(status().isBadRequest());
        }
    }

    @Test
    void anAdminIsFasterThanTheClock() throws Exception {
        paid(priya, trip, false, 3);
        release("VAN", trip).andExpect(status().isOk());
        leavesInMinutes(60);
        run("releaseDue");
        now("MANUALLY_RELEASED");
        assertThat(told(owner, "COMPANY").stream().filter("PASSENGERS_RELEASED"::equals)).hasSize(1);
    }

    @Test
    void aCancelledTripClosesAgain() throws Exception {
        paid(priya, trip, false, 3);
        release("VAN", trip).andExpect(status().isOk());
        as(owner, post("/api/v1/trips/" + trip + "/cancel").content("{\"reason\": \"The van broke down\", \"refundPassengers\": true}")).andExpect(status().isOk());
        secret(as(owner, get("/api/v1/trips/" + trip + "/passengers")));
        secret(as(owner, get("/api/v1/owner/bookings")));

        var next = secondTrip(owner, LATER.plus(Duration.ofDays(2)), 4800);
        as(priya, get("/api/v1/bookings")).andExpect(status().isOk());
        paid(priya, next, false, 3);
        as(owner, post("/api/v1/trips/" + next + "/cancel").content("{\"reason\": \"The van broke down\", \"refundPassengers\": true}")).andExpect(status().isOk());
        release("VAN", next).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("TRIP_NOT_POSSIBLE"));
    }

    @Test
    void onlyWhoDrivesNowSeesThem() throws Exception {
        paid(priya, trip, false, 3);
        var first = driverOf(trip);
        release("VAN", trip).andExpect(status().isOk());
        var driver = approvedDriver(owner, person("PASSENGER"));
        as(owner, post("/api/v1/trips/" + trip + "/assignments/replace-driver").content("{\"driverId\": \"" + driver + "\", \"reason\": \"Ill\"}")).andExpect(status().isOk());
        as(first, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(status().isNotFound());
        var second = driverOf(trip);
        assertThat(second.id()).isNotEqualTo(first.id());
        as(second, get("/api/v1/driver/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").value("Test Passenger"));

        jdbc.sql("UPDATE drivers SET account_status = 'SUSPENDED' WHERE id = ?::uuid").param(driver).update();
        var answer = as(second, get("/api/v1/driver/trips/" + trip + "/passengers")).andReturn().getResponse().getContentAsString();
        assertThat(answer).doesNotContain("Test Passenger", "775550142");
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$[0].fullName").exists());
        jdbc.sql("UPDATE owners SET verification_status = 'SUSPENDED' WHERE user_id = ?").param(owner.id()).update();
        assertThat(as(owner, get("/api/v1/trips/" + trip + "/passengers")).andReturn().getResponse().getContentAsString()).doesNotContain("Test Passenger", "775550142");
    }

    @Test
    void aFullVanCountsWomenAndMenToo() throws Exception {
        var body = """
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "passengers": 8, "fullName": "Test Passenger", "phone": "+94775550142", "women": %d, "men": 3}""";
        as(priya, post("/api/v1/bookings/full-van").header("Idempotency-Key", "a".repeat(20)).content(body.formatted(trip, stop(trip, true), stop(trip, false), 6)))
                .andExpect(jsonPath("$.code").value("GROUP_WRONG"));
        var id = read(as(priya, post("/api/v1/bookings/full-van").header("Idempotency-Key", "b".repeat(20)).content(body.formatted(trip, stop(trip, true), stop(trip, false), 4)))
                .andExpect(status().isCreated()), "$.id");
        pay(priya, id);
        as(owner, get("/api/v1/trips/" + trip + "/passenger-summary")).andExpect(jsonPath("$.passengers").value(8)).andExpect(jsonPath("$.women").value(4)).andExpect(jsonPath("$.men").value(3))
                .andExpect(jsonPath("$.notStated").value(1)).andExpect(jsonPath("$.bookings").value(1));
    }

    // ---- steps

    private Void due() {
        run("releaseDue");
        return null;
    }

    private void now(String wanted) throws Exception {
        as(owner, get("/api/v1/trips/" + trip + "/passenger-summary")).andExpect(jsonPath("$.status").value(wanted));
    }

    private ResultActions settings(boolean automatic, int hours) throws Exception {
        return as(admin, put(ADMIN + "/settings").content("{\"automatic\": %s, \"hoursBefore\": %d}".formatted(automatic, hours)));
    }

    private static void secret(ResultActions answer) throws Exception {
        answer.andExpect(status().isOk());
        assertThat(answer.andReturn().getResponse().getContentAsString()).doesNotContain("Test Passenger", "775550142");
    }

    private void leavesInMinutes(int minutes) {
        leavesIn(jdbc.sql("SELECT id::text FROM bookings WHERE trip_id = ?::uuid LIMIT 1").param(trip).query(String.class).single(), minutes);
    }
}
