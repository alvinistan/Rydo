package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** Passengers and owners rate each other after a shared trip. */
class CarReviewsTest extends CarBookingSteps {

    private static final String OWN = "/api/v1/car-sharing/owner/reviews";
    private static final String ALL = "/api/v1/admin/car-sharing/reviews";

    private String id;

    @BeforeEach
    void aPaidSeat() throws Exception {
        jdbc.sql("UPDATE users SET full_name = 'Meena Ravi' WHERE phone = ?").param(passenger.phone()).update();
        id = paid(passenger, 1);
    }

    @Test
    void neitherSeesTheReviewOfTheOtherBeforeBothHaveWritten() throws Exception {
        rate(passenger, 5, "Good").andExpect(jsonPath("$.code").value("REVIEW_CLOSED"));
        arrive();
        rate(person("PASSENGER"), 5, "x").andExpect(status().isNotFound());
        rate(passenger, 6, null).andExpect(status().is4xxClientError());
        booking(passenger, id).andExpect(jsonPath("$.rateUntil").exists());
        as(owner, get(OWN)).andExpect(jsonPath("$.toRate[0].name").value("Meena R.")).andExpect(jsonPath("$.rating").doesNotExist());
        rate(passenger, 4, "  Safe driver ").andExpect(status().isCreated()).andExpect(jsonPath("$.mine.comment").value("Safe driver")).andExpect(jsonPath("$.until").doesNotExist());
        rate(passenger, 1, null).andExpect(jsonPath("$.code").value("REVIEW_WRITTEN"));
        booking(passenger, id).andExpect(jsonPath("$.rateUntil").doesNotExist());
        of(owner).andExpect(jsonPath("$.theirs").doesNotExist()).andExpect(jsonPath("$.until").exists());
        as(owner, get(OWN)).andExpect(jsonPath("$.reviews.length()").value(0));
        assertThat(told(owner)).containsExactly("RATED_BY_PASSENGER");
        rate(owner, 5, null).andExpect(jsonPath("$.theirs.rating").value(4)).andExpect(jsonPath("$.theirs.name").value("Meena R."));
        of(passenger).andExpect(jsonPath("$.theirs.rating").value(5)).andExpect(jsonPath("$.theirs.comment").doesNotExist()).andExpect(jsonPath("$.name").isNotEmpty());
        as(owner, get(OWN)).andExpect(jsonPath("$.rating.average").value(4.0)).andExpect(jsonPath("$.rating.count").value(1)).andExpect(jsonPath("$.stars[3]").value(1))
                .andExpect(jsonPath("$.reviews[0].name").value("Meena R.")).andExpect(jsonPath("$.toRate.length()").value(0));
        assertThat(told(passenger)).contains("REVIEWS_OPEN");
    }

    @Test
    void afterSevenDaysTheReviewIsOpenAndNobodyCanAnswerIt() throws Exception {
        arrive();
        rate(passenger, 2, "Late").andExpect(status().isCreated());
        later("6 days 23 hours");
        of(owner).andExpect(jsonPath("$.theirs").doesNotExist());
        later("7 days");
        of(owner).andExpect(jsonPath("$.theirs.rating").value(2)).andExpect(jsonPath("$.until").doesNotExist());
        rate(owner, 1, "Revenge").andExpect(jsonPath("$.code").value("REVIEW_CLOSED"));
        as(owner, get(OWN)).andExpect(jsonPath("$.toRate.length()").value(0));
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO cs_reviews (booking_id, about, author_id, rating) SELECT ?::uuid, 'PASSENGER', id, 1 FROM users WHERE phone = ?")
                .params(id, owner.phone()).update()).isInstanceOf(DataAccessException.class);
        assertThatThrownBy(() -> jdbc.sql("UPDATE cs_reviews SET rating = 5").update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void passengersSeeTheOwnerBeforeTheyBook() throws Exception {
        arrive();
        rate(passenger, 4, "Safe driver");
        rate(owner, 5, null);
        trip = draft(3, 3);
        publish(trip).andExpect(status().isOk());
        var detail = "/api/v1/car-sharing/trips/" + trip;
        mvc.perform(get(detail)).andExpect(jsonPath("$.offer.rating.average").value(4.0)).andExpect(jsonPath("$.offer.rating.count").value(1));
        mvc.perform(get(detail + "/owner")).andExpect(status().isOk()).andExpect(jsonPath("$.tripsFinished").value(1)).andExpect(jsonPath("$.tripsCancelled").value(0))
                .andExpect(jsonPath("$.reviews[0].comment").value("Safe driver")).andExpect(jsonPath("$.answerMinutes").doesNotExist());
        // The owner sees how others rated somebody who offers a price, and the passenger does not.
        var offer = id(as(passenger, post(detail + "/offers").content("{\"seats\":1,\"seatPrice\":4000}")).andExpect(status().isCreated()).andExpect(jsonPath("$.passengerRating").doesNotExist()));
        as(owner, get("/api/v1/car-sharing/owner/offers/" + offer)).andExpect(jsonPath("$.passengerRating.average").value(5.0));
        id = paid(person("PASSENGER"), 1);
        as(owner, post(MINE + "/" + trip + "/cancel").content("{\"refundPassengers\":true}")).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT let_down FROM cs_trips WHERE id = ?::uuid").param(trip).query(Boolean.class).single()).isTrue();
        mvc.perform(get(detail + "/owner")).andExpect(status().isNotFound());
        mvc.perform(get(OWN)).andExpect(status().isUnauthorized());
    }

    @Test
    void theTeamCanHideAReview() throws Exception {
        arrive();
        rate(passenger, 1, "Bad words");
        rate(owner, 5, null);
        as(owner, get(ALL)).andExpect(status().isForbidden());
        var review = com.jayway.jsonpath.JsonPath.<String>read(
                as(admin, get(ALL + "?low=true")).andExpect(jsonPath("$[0].open").value(true)).andExpect(jsonPath("$[0].author").value("Meena Ravi"))
                        .andExpect(jsonPath("$[0].about").value("OWNER")).andReturn().getResponse().getContentAsString(), "$[0].id");
        as(admin, post(ALL + "/" + review + "/hide").content("{\"reason\":\" \"}")).andExpect(status().is4xxClientError());
        as(admin, post(ALL + "/" + review + "/hide").content("{\"reason\":\"Insults\"}")).andExpect(jsonPath("$.hiddenReason").value("Insults")).andExpect(jsonPath("$.open").value(false));
        as(owner, get(OWN)).andExpect(jsonPath("$.rating").doesNotExist()).andExpect(jsonPath("$.reviews.length()").value(0));
        // The other one stays open, because both did write.
        of(passenger).andExpect(jsonPath("$.theirs.rating").value(5)).andExpect(jsonPath("$.mine.rating").value(1));
        as(admin, post(ALL + "/" + review + "/show")).andExpect(jsonPath("$.open").value(true));
        as(owner, get(OWN)).andExpect(jsonPath("$.rating.count").value(1));
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id::text = ? ORDER BY id").param(review).query(String.class).list()).containsExactly("HIDE", "SHOW");
    }

    private void arrive() throws Exception {
        departs("-1 hour");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\":[]}")).andExpect(status().isOk());
    }

    private void later(String time) {
        jdbc.sql("ALTER TABLE cs_trips DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE cs_trips SET started_at = now() - ?::interval - interval '1 hour', completed_at = now() - ?::interval WHERE id = ?::uuid").params(time, time, trip).update();
        jdbc.sql("ALTER TABLE cs_trips ENABLE TRIGGER USER").update();
    }

    private ResultActions of(Person person) throws Exception {
        return as(person, get(BOOKINGS + "/" + id + "/review"));
    }

    private ResultActions rate(Person person, int stars, String comment) throws Exception {
        return as(person, post(BOOKINGS + "/" + id + "/review").content("{\"rating\":%d%s}".formatted(stars, comment == null ? "" : ",\"comment\":\"" + comment + "\"")));
    }

    private List<String> told(Person person) {
        return jdbc.sql("SELECT code FROM notifications n JOIN users u ON u.id = n.user_id WHERE u.phone = ? AND code IN ('RATED_BY_PASSENGER','RATED_BY_OWNER','REVIEWS_OPEN') ORDER BY n.created_at")
                .param(person.phone()).query(String.class).list();
    }
}
