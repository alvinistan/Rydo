package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;
import static org.hamcrest.Matchers.greaterThanOrEqualTo;
import static org.hamcrest.Matchers.lessThanOrEqualTo;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.live.LiveSource;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataAccessException;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.ResultActions;

/** Where a van is: only during its trip, and only for its passengers and the people they send a link. */
class TrackingTest extends TravelSteps {

    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    @Autowired
    List<LiveSource> sources;

    private Person priya;
    private String trip;
    private String id;

    @BeforeEach
    void aPaidBooking() throws Exception {
        priya = person("PASSENGER");
        trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        id = paid(priya, trip, false, 3);
    }

    /** Scenario 15 of the brief. */
    @Test
    void theLocationIsSharedOnlyDuringTheTrip() throws Exception {
        send(0, 6.93, 79.86).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        track().andExpect(jsonPath("$.now.state").value("WAITING")).andExpect(jsonPath("$.now.position").doesNotExist());
        start(-60);
        track().andExpect(jsonPath("$.now.state").value("ON_THE_ROAD")).andExpect(jsonPath("$.now.position").doesNotExist());
        send(0, 6.93, 79.86).andExpect(status().isOk()).andExpect(jsonPath("$.nextInSeconds").value(10));
        track().andExpect(jsonPath("$.now.position.latitude").value(6.93)).andExpect(jsonPath("$.stops.length()").value(2)).andExpect(jsonPath("$.ticket").isNotEmpty());
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/complete")).andExpect(status().isOk());
        send(0, 9.0, 80.4).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        track().andExpect(jsonPath("$.now.state").value("ENDED")).andExpect(jsonPath("$.now.position").doesNotExist());
        assertThat(points()).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("""
                INSERT INTO driver_locations (trip_id, recorded_at, assignment_id, geo) SELECT trip_id, now(), assignment_id, geo FROM driver_locations WHERE trip_id = ?::uuid
                """).param(trip).update()).isInstanceOf(DataAccessException.class);
    }

    @Test
    void onlyTheDriverSendsAndOnlyPassengersLook() throws Exception {
        start(-60);
        var stranger = person("PASSENGER");
        for (var person : List.of(priya, owner, stranger)) {
            as(person, location(0, 7, 80)).andExpect(status().is4xxClientError());
        }
        send(0, 7, 80).andExpect(status().isOk());
        for (var path : List.of("tracking", "share")) {
            as(stranger, get("/api/v1/bookings/" + id + "/" + path)).andExpect(status().isNotFound());
        }
        as(stranger, post("/api/v1/bookings/" + id + "/share")).andExpect(status().isNotFound());
        as(stranger, delete("/api/v1/bookings/" + id + "/share")).andExpect(status().isNotFound());
        assertThat(points()).isEqualTo(1);
        send(0, 91, 80).andExpect(status().isBadRequest());
    }

    /** A phone without a connection sends its points later. */
    @Test
    void latePointsKeepTheirTime() throws Exception {
        start(-60);
        jdbc.sql("UPDATE trips SET actual_started_at = now() - interval '30 minutes' WHERE id = ?::uuid").param(trip).update();
        send(0, 8.0, 80.2).andExpect(status().isOk());
        send(600_000, 7.5, 80.1).andExpect(status().isOk());
        // Before the trip started, so nobody's business.
        send(3_000_000, 6.0, 80.0).andExpect(status().isOk());
        track().andExpect(jsonPath("$.now.position.latitude").value(8.0));
        assertThat(points()).isEqualTo(2);
    }

    @Test
    void theArrivalFollowsTheTimetable() throws Exception {
        // At the start one hour after the departure: one hour late.
        start(-60);
        send(0, latitude("Colombo"), longitude("Colombo"));
        track().andExpect(jsonPath("$.now.lateMinutes").value(greaterThanOrEqualTo(59))).andExpect(jsonPath("$.now.lateMinutes").value(lessThanOrEqualTo(61)));
        var planned = Instant.parse(read(track(), "$.stops[1].at"));
        var expected = Instant.parse(read(track(), "$.now.arrivesAt"));
        assertThat(ChronoUnit.MINUTES.between(planned, expected)).isCloseTo(60, within(1L));
        // Half of the way after one of eight hours: nobody is told to come early.
        send(0, (latitude("Colombo") + latitude("Jaffna")) / 2, (longitude("Colombo") + longitude("Jaffna")) / 2);
        track().andExpect(jsonPath("$.now.lateMinutes").value(0));
        assertThat(Instant.parse(read(track(), "$.now.arrivesAt"))).isEqualTo(planned);
    }

    @Test
    void familyFollowsWithALink() throws Exception {
        as(priya, get("/api/v1/bookings/" + id + "/share")).andExpect(jsonPath("$.link").doesNotExist());
        var link = read(as(priya, post("/api/v1/bookings/" + id + "/share")).andExpect(status().isOk()), "$.link");
        as(priya, post("/api/v1/bookings/" + id + "/share")).andExpect(jsonPath("$.link").value(link));
        var token = link.substring(link.indexOf('#') + 1);
        assertThat(jdbc.sql("SELECT count(*) FROM trip_shares WHERE token_hash = ?").param(token).query(Integer.class).single()).isZero();
        start(-60);
        send(0, 7, 80);
        var seen = follow(token).andExpect(status().isOk()).andExpect(jsonPath("$.now.position.latitude").value(7.0)).andReturn().getResponse().getContentAsString();
        assertThat(seen).doesNotContain("Test Passenger", "+947", id);
        follow("nonsense").andExpect(status().isNotFound());

        var share = jdbc.sql("SELECT id FROM trip_shares WHERE booking_id = ?::uuid").param(id).query(UUID.class).single();
        assertThat(live("share", share)).isTrue();
        assertThat(live("booking", UUID.fromString(id))).isTrue();
        as(priya, delete("/api/v1/bookings/" + id + "/share")).andExpect(status().isNoContent());
        follow(token).andExpect(jsonPath("$.code").value("SHARE_NOT_FOUND"));
        assertThat(live("share", share)).isFalse();
        // A new link does not open the old one again.
        assertThat(read(as(priya, post("/api/v1/bookings/" + id + "/share")), "$.link")).isNotEqualTo(link);
        follow(token).andExpect(status().isNotFound());

        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/complete")).andExpect(status().isOk());
        as(priya, post("/api/v1/bookings/" + id + "/share")).andExpect(jsonPath("$.code").value("TRIP_ENDED"));
    }

    @Test
    void oldPointsAreDeleted() throws Exception {
        start(-60);
        jdbc.sql("UPDATE trips SET actual_started_at = now() - interval '40 days' WHERE id = ?::uuid").param(trip).update();
        jdbc.sql("""
                INSERT INTO driver_locations (trip_id, recorded_at, assignment_id, geo) SELECT trip_id, now() - make_interval(days => d), id, ST_MakePoint(80, 7)::geography
                FROM trip_assignments, unnest(ARRAY[1, 29, 31, 39]) d WHERE trip_id = ?::uuid AND status = 'ON_TRIP'
                """).param(trip).update();
        run("Tracking.removeOld");
        assertThat(points()).isEqualTo(2);
    }

    // ---- steps

    private void start(int minutes) throws Exception {
        leavesIn(id, minutes);
        jdbc.sql("UPDATE trip_stops s SET planned_at = CASE WHEN s.stop_no = 1 THEN t.departs_at ELSE t.arrives_at END FROM trips t WHERE t.id = s.trip_id AND t.id = ?::uuid").param(trip).update();
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder location(int age, double latitude, double longitude) {
        return post("/api/v1/driver/trips/" + trip + "/location")
                .content("{\"points\": [{\"ageMs\": %d, \"latitude\": %s, \"longitude\": %s, \"accuracyM\": 12.5}]}".formatted(age, latitude, longitude));
    }

    private ResultActions send(int age, double latitude, double longitude) throws Exception {
        return as(driverOf(trip), location(age, latitude, longitude));
    }

    private ResultActions track() throws Exception {
        return as(priya, get("/api/v1/bookings/" + id + "/tracking")).andExpect(status().isOk());
    }

    private ResultActions follow(String token) throws Exception {
        return mvc.perform(post("/api/v1/tracking/shared").contentType(MediaType.APPLICATION_JSON).content("{\"token\": \"" + token + "\"}"));
    }

    private boolean live(String kind, UUID one) {
        return sources.stream().filter(source -> source.kind().equals(kind)).findFirst().orElseThrow().now(Set.of(one)).containsKey(one);
    }

    private int points() {
        return jdbc.sql("SELECT count(*) FROM driver_locations WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single();
    }

    private double latitude(String name) {
        return jdbc.sql("SELECT ST_Y(geo::geometry) FROM locations WHERE id = ?::uuid").param(place(name)).query(Double.class).single();
    }

    private double longitude(String name) {
        return jdbc.sql("SELECT ST_X(geo::geometry) FROM locations WHERE id = ?::uuid").param(place(name)).query(Double.class).single();
    }
}
