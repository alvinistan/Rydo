package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** Passengers rate the company that drove them, once, and search shows the average. */
class ReviewsTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    @Test
    void aFinishedTripIsRatedOnce() throws Exception {
        var priya = person("PASSENGER");
        jdbc.sql("UPDATE users SET full_name = 'Priya Test Selvan' WHERE id = ?").param(priya.id()).update();
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var next = secondTrip(owner, LATER.plus(2, ChronoUnit.DAYS), 4800);
        var id = paid(priya, trip, false, 1);
        rate(priya, id, 5, "Clean van").andExpect(jsonPath("$.code").value("TRIP_NOT_FINISHED"));
        open(priya).andExpect(jsonPath("$", hasSize(0)));
        offer(next).andExpect(jsonPath("$.offer.rating").doesNotExist());

        drive(id);
        open(priya).andExpect(jsonPath("$", contains(id)));
        for (var other : List.of(owner, person("PASSENGER"))) {
            rate(other, id, 1, "x").andExpect(jsonPath("$.code").value("BOOKING_NOT_FOUND"));
        }
        rate(priya, id, 6, "x").andExpect(status().isBadRequest());
        rate(priya, id, 4, " Clean van ").andExpect(status().isCreated()).andExpect(jsonPath("$.praise", contains("ON_TIME", "CLEAN_VAN")));
        rate(priya, id, 1, "Changed").andExpect(jsonPath("$.rating").value(4)).andExpect(jsonPath("$.comment").value("Clean van"));
        open(priya).andExpect(jsonPath("$", hasSize(0)));

        offer(next).andExpect(jsonPath("$.offer.rating.average").value(4.0)).andExpect(jsonPath("$.offer.rating.reviews").value(1));
        mvc.perform(get("/api/v1/trips/" + next + "/reviews")).andExpect(jsonPath("$.reviews", hasSize(1))).andExpect(jsonPath("$.reviews[0].author").value("Priya S."))
                .andExpect(jsonPath("$.reviews[0].rating").value(4)).andExpect(jsonPath("$.reviews[0].comment").value("Clean van"));
        mvc.perform(get("/api/v1/trips/" + trip + "/reviews")).andExpect(status().is4xxClientError());

        assertThatThrownBy(() -> jdbc.sql("UPDATE reviews SET rating = 5 WHERE booking_id = ?::uuid").param(id).update()).isInstanceOf(DataAccessException.class);
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM reviews WHERE booking_id = ?::uuid").param(id).update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void onlyAnAdminHidesAReview() throws Exception {
        var priya = person("PASSENGER");
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var next = secondTrip(owner, LATER.plus(2, ChronoUnit.DAYS), 4800);
        var booking = paid(priya, trip, false, 1);
        drive(booking);
        rate(priya, booking, 1, "Bad words").andExpect(status().isCreated());
        var review = jdbc.sql("SELECT id::text FROM reviews WHERE booking_id = ?::uuid").param(booking).query(String.class).single();
        var path = "/api/v1/admin/reviews/" + review + "/decision";
        as(owner, post(path).content("{\"hidden\": true, \"reason\": \"x\"}")).andExpect(status().isForbidden());
        as(admin, get("/api/v1/admin/reviews")).andExpect(jsonPath("$[*].id", hasItem(review)));
        as(admin, post(path).content("{\"hidden\": true, \"reason\": \" \"}")).andExpect(status().isBadRequest());
        as(admin, post(path).content("{\"hidden\": true, \"reason\": \"Bad language\"}")).andExpect(jsonPath("$.hidden").value(true)).andExpect(jsonPath("$.from.nameEn").value("Colombo"));
        offer(next).andExpect(jsonPath("$.offer.rating").doesNotExist());
        mvc.perform(get("/api/v1/trips/" + next + "/reviews")).andExpect(jsonPath("$.reviews", hasSize(0)));
        // The passenger still sees the own words, and cannot write new ones.
        as(priya, get("/api/v1/bookings/" + booking + "/review")).andExpect(jsonPath("$.comment").value("Bad words"));
        as(admin, get("/api/v1/admin/reviews?hidden=true")).andExpect(jsonPath("$[*].id", hasItem(review)));
        as(admin, post(path).content("{\"hidden\": false, \"reason\": \"It is fine\"}")).andExpect(jsonPath("$.hidden").value(false));
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id = ?::uuid ORDER BY created_at, id").param(review).query(String.class).list()).containsExactly("HIDE", "SHOW");
    }

    @Test
    void theCompanyReadsItsReviewsAndIsToldWhenItWants() throws Exception {
        var priya = person("PASSENGER");
        jdbc.sql("UPDATE users SET full_name = 'Priya Test Selvan' WHERE id = ?").param(priya.id()).update();
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        mine(owner).andExpect(jsonPath("$.rating").doesNotExist()).andExpect(jsonPath("$.stars", contains(0, 0, 0, 0, 0)));
        as(owner, get("/api/v1/owner/alerts")).andExpect(jsonPath("$.topics", hasSize(4)));
        var first = paid(priya, trip, false, 1);
        var second = paid(priya, trip, false, 2);
        drive(first);
        rate(priya, first, 4, "Clean van").andExpect(status().isCreated());
        assertThat(told(owner)).as("switched off at first").doesNotContain("REVIEW_WRITTEN");

        as(owner, put("/api/v1/owner/alerts").content("{\"topics\": [\"REVIEWS\"]}")).andExpect(status().isOk()).andExpect(jsonPath("$.topics", contains("REVIEWS")));
        rate(priya, second, 1, null).andExpect(status().isCreated());
        rate(priya, second, 1, null);
        assertThat(told(owner)).filteredOn("REVIEW_WRITTEN"::equals).hasSize(1);
        var page = mine(owner).andExpect(jsonPath("$.rating.average").value(2.5)).andExpect(jsonPath("$.stars", contains(1, 0, 0, 1, 0)))
                .andExpect(jsonPath("$.vans", hasSize(1))).andExpect(jsonPath("$.vans[0].reviews").value(2)).andExpect(jsonPath("$.reviews", hasSize(2)))
                .andExpect(jsonPath("$.reviews[0].author").value("Priya S.")).andExpect(jsonPath("$.reviews[0].from.nameEn").value("Colombo"));
        assertThat(page.andReturn().getResponse().getContentAsString()).doesNotContain("Selvan", first, priya.phone());
        var other = person("PASSENGER");
        mine(other).andExpect(jsonPath("$.code").value("NO_COMPANY"));
        approvedCompany(other);
        mine(other).andExpect(jsonPath("$.reviews", hasSize(0)));

        var id = jdbc.sql("SELECT id::text FROM reviews WHERE booking_id = ?::uuid").param(second).query(String.class).single();
        as(admin, post("/api/v1/admin/reviews/" + id + "/decision").content("{\"hidden\": true, \"reason\": \"x\"}")).andExpect(status().isOk());
        mine(owner).andExpect(jsonPath("$.rating.average").value(4.0)).andExpect(jsonPath("$.stars", contains(0, 0, 0, 1, 0))).andExpect(jsonPath("$.reviews", hasSize(1)));
    }

    private ResultActions mine(Person person) throws Exception {
        return as(person, get("/api/v1/owner/reviews"));
    }

    private List<String> told(Person person) {
        return jdbc.sql("SELECT code FROM notifications WHERE user_id = ? ORDER BY created_at, id").param(person.id()).query(String.class).list();
    }

    @Test
    void aMovedPassengerRatesTheNewCompanyAndOnlyForThirtyDays() throws Exception {
        var priya = person("PASSENGER");
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        var id = paid(priya, from, false, 3);
        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        drive(id);
        jdbc.sql("UPDATE trips SET actual_completed_at = now() - interval '31 days', actual_started_at = now() - interval '32 days' WHERE id = ?::uuid").param(to).update();
        open(priya).andExpect(jsonPath("$", hasSize(0)));
        rate(priya, id, 5, null).andExpect(jsonPath("$.code").value("TOO_LATE_TO_REVIEW"));
        jdbc.sql("UPDATE trips SET actual_completed_at = now() - interval '29 days' WHERE id = ?::uuid").param(to).update();
        rate(priya, id, 5, null).andExpect(status().isCreated());
        assertThat(jdbc.sql("SELECT o.user_id FROM reviews r JOIN owners o ON o.id = r.owner_id WHERE r.booking_id = ?::uuid").param(id).query(UUID.class).single()).isEqualTo(jana.id());
    }

    private ResultActions rate(Person person, String booking, int rating, String comment) throws Exception {
        return as(person, post("/api/v1/bookings/" + booking + "/review").content("{\"rating\": %d, \"praise\": [\"CLEAN_VAN\", \"ON_TIME\"], \"comment\": %s}"
                .formatted(rating, comment == null ? "null" : "\"" + comment + "\"")));
    }

    private ResultActions open(Person person) throws Exception {
        return as(person, get("/api/v1/bookings/to-review")).andExpect(status().isOk());
    }

    private ResultActions offer(String trip) throws Exception {
        return mvc.perform(get("/api/v1/trips/" + trip + "/offer")).andExpect(status().isOk());
    }
}
