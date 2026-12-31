package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.live.LiveSource;
import com.jayway.jsonpath.JsonPath;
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
import org.springframework.scheduling.config.ScheduledTaskHolder;
import org.springframework.test.web.servlet.ResultActions;

/** Where a shared car is: only during its trip, and only for its owner, its passengers and the people they send a link. */
class CarTrackingTest extends CarBookingSteps {

    @Autowired
    List<LiveSource> sources;

    @Autowired
    ScheduledTaskHolder schedule;

    private String id;

    @BeforeEach
    void aPaidSeat() throws Exception {
        id = paid(passenger, 1);
    }

    @Test
    void theLocationIsSharedOnlyDuringTheTrip() throws Exception {
        send(0, 6.93, 79.86).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        track().andExpect(jsonPath("$.now.state").value("WAITING")).andExpect(jsonPath("$.now.position").doesNotExist());
        start("-1 hour");
        track().andExpect(jsonPath("$.now.state").value("ON_THE_ROAD")).andExpect(jsonPath("$.now.position").doesNotExist());
        send(0, 6.93, 79.86).andExpect(status().isOk()).andExpect(jsonPath("$.nextInSeconds").value(10));
        track().andExpect(jsonPath("$.now.position.latitude").value(6.93)).andExpect(jsonPath("$.stops.length()").value(3)).andExpect(jsonPath("$.ticket").isNotEmpty())
                .andExpect(jsonPath("$.traveller").doesNotExist());
        finish();
        send(0, 9.0, 80.4).andExpect(jsonPath("$.code").value("TRIP_NOT_STARTED"));
        track().andExpect(jsonPath("$.now.state").value("ENDED")).andExpect(jsonPath("$.now.position").doesNotExist());
        assertThat(points()).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO cs_locations (trip_id, recorded_at, geo) SELECT trip_id, now(), geo FROM cs_locations WHERE trip_id = ?::uuid").param(trip).update())
                .isInstanceOf(DataAccessException.class);
    }

    @Test
    void onlyTheOwnerSendsAndOnlyTravellersLook() throws Exception {
        var unpaid = person("PASSENGER");
        var held = held(unpaid, 2);
        as(unpaid, get(BOOKINGS + "/" + held + "/tracking")).andExpect(status().isNotFound());
        start("-1 hour");
        var stranger = person("PASSENGER");
        for (var person : List.of(passenger, stranger)) {
            as(person, post(MINE + "/" + trip + "/location").content(point(0, 7, 80))).andExpect(status().is4xxClientError());
            as(person, get(MINE + "/" + trip + "/tracking")).andExpect(status().isNotFound());
        }
        mvc.perform(get(BOOKINGS + "/" + id + "/tracking")).andExpect(status().isUnauthorized());
        for (var path : List.of("tracking", "share")) {
            as(stranger, get(BOOKINGS + "/" + id + "/" + path)).andExpect(status().isNotFound());
        }
        as(stranger, post(BOOKINGS + "/" + id + "/share")).andExpect(status().isNotFound());
        as(stranger, delete(BOOKINGS + "/" + id + "/share")).andExpect(status().isNotFound());
        assertThat(points()).isZero();
        send(0, 91, 80).andExpect(status().isBadRequest());
        send(0, 7, 80).andExpect(status().isOk());
        as(owner, get(MINE + "/" + trip + "/tracking")).andExpect(jsonPath("$.now.position.latitude").value(7.0)).andExpect(jsonPath("$.dropoff.nameEn").value("Jaffna"));
        assertThat(live("car-trip", trip)).isTrue();
        assertThat(live("car-booking", held)).isFalse();
    }

    /** A cancelled booking no longer shows the car. */
    @Test
    void whoeverCancelsSeesNothingMore() throws Exception {
        assertThat(live("car-booking", id)).isTrue();
        var link = share();
        as(passenger, post(BOOKINGS + "/" + id + "/cancel").content("{\"refund\": 4500}")).andExpect(status().isOk());
        as(passenger, get(BOOKINGS + "/" + id + "/tracking")).andExpect(status().isNotFound());
        assertThat(live("car-booking", id)).isFalse();
        follow(token(link)).andExpect(jsonPath("$.code").value("SHARE_NOT_FOUND"));
    }

    @Test
    void latePointsKeepTheirTime() throws Exception {
        start("-1 hour");
        startedBefore("30 minutes");
        send(0, 8.0, 80.2).andExpect(status().isOk());
        send(600_000, 7.5, 80.1).andExpect(status().isOk());
        // Before the trip started, so nobody's business.
        send(3_000_000, 6.0, 80.0).andExpect(status().isOk());
        track().andExpect(jsonPath("$.now.position.latitude").value(8.0));
        assertThat(points()).isEqualTo(2);
    }

    @Test
    void theArrivalAndTheWayLeftFollowTheTimetable() throws Exception {
        start("-1 hour");
        // Still at the first stop one hour after the departure.
        at("Colombo");
        var late = read("$.now.lateMinutes", Integer.class);
        assertThat(late).isCloseTo(60, within(1));
        assertThat(ChronoUnit.MINUTES.between(Instant.parse(read("$.stops[2].at", String.class)), Instant.parse(read("$.now.arrivesAt", String.class)))).isCloseTo(60, within(1L));
        var whole = jdbc.sql("SELECT distance_m / 1000.0 FROM cs_trips WHERE id = ?::uuid").param(trip).query(Double.class).single();
        assertThat((double) read("$.now.kmLeft", Integer.class)).isCloseTo(whole, within(1.0));
        track().andExpect(jsonPath("$.now.nextStop.nameEn").value("Vavuniya"));
        // Further than planned, so nobody is told to come early.
        at("Vavuniya");
        track().andExpect(jsonPath("$.now.lateMinutes").value(0)).andExpect(jsonPath("$.now.nextStop.nameEn").value("Jaffna"));
        assertThat((double) read("$.now.kmLeft", Integer.class)).isLessThan(whole).isPositive();
        at("Jaffna");
        track().andExpect(jsonPath("$.now.kmLeft").value(0)).andExpect(jsonPath("$.now.nextStop").doesNotExist());
    }

    @Test
    void familyFollowsWithALink() throws Exception {
        jdbc.sql("UPDATE users SET full_name = 'K. Priya Selvan' WHERE id = ?").param(passenger.id()).update();
        as(passenger, get(BOOKINGS + "/" + id + "/share")).andExpect(jsonPath("$.link").doesNotExist());
        var link = share();
        assertThat(share()).isEqualTo(link).contains("/follow-car#");
        assertThat(jdbc.sql("SELECT count(*) FROM cs_share_links WHERE token_hash = ?").param(token(link)).query(Integer.class).single()).isZero();
        start("-1 hour");
        send(0, 7, 80);
        var seen = follow(token(link)).andExpect(status().isOk()).andExpect(jsonPath("$.now.position.latitude").value(7.0)).andExpect(jsonPath("$.traveller").value("Priya"))
                .andReturn().getResponse().getContentAsString();
        assertThat(seen).doesNotContain("Selvan", "Passenger 1", "+947", id);
        follow("nonsense").andExpect(status().isNotFound());
        // A link of one service opens nothing in the other.
        mvc.perform(post("/api/v1/tracking/shared").contentType(MediaType.APPLICATION_JSON).content("{\"token\": \"" + token(link) + "\"}")).andExpect(status().isNotFound());

        var share = jdbc.sql("SELECT id::text FROM cs_share_links WHERE booking_id = ?::uuid").param(id).query(String.class).single();
        assertThat(live("car-share", share)).isTrue();
        as(passenger, delete(BOOKINGS + "/" + id + "/share")).andExpect(status().isNoContent());
        follow(token(link)).andExpect(jsonPath("$.code").value("SHARE_NOT_FOUND"));
        assertThat(live("car-share", share)).isFalse();
        assertThat(share()).isNotEqualTo(link);
        follow(token(link)).andExpect(status().isNotFound());

        finish();
        as(passenger, post(BOOKINGS + "/" + id + "/share")).andExpect(jsonPath("$.code").value("TRIP_ENDED"));
    }

    @Test
    void oldPointsAreDeleted() throws Exception {
        start("-1 hour");
        startedBefore("40 days");
        jdbc.sql("INSERT INTO cs_locations (trip_id, recorded_at, geo) SELECT ?::uuid, now() - make_interval(days => d), ST_MakePoint(80, 7)::geography FROM unnest(ARRAY[1, 29, 31, 39]) d")
                .param(trip).update();
        schedule.getScheduledTasks().stream().filter(one -> one.toString().endsWith("CarTracking.removeOldPoints")).findFirst().orElseThrow().getTask().getRunnable().run();
        assertThat(points()).isEqualTo(2);
    }

    // ---- steps

    private void start(String departs) throws Exception {
        departs(departs);
        jdbc.sql("ALTER TABLE cs_trip_stops DISABLE TRIGGER USER").update();
        jdbc.sql("""
                UPDATE cs_trip_stops s SET planned_at = t.departs_at + (t.arrives_at - t.departs_at) * (s.stop_no - f.first) / (f.last - f.first)
                FROM cs_trips t, (SELECT min(stop_no) AS first, max(stop_no) AS last FROM cs_trip_stops WHERE trip_id = ?::uuid) f WHERE t.id = s.trip_id AND t.id = ?::uuid
                """).params(trip, trip).update();
        jdbc.sql("ALTER TABLE cs_trip_stops ENABLE TRIGGER USER").update();
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
    }

    private void finish() throws Exception {
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": []}")).andExpect(status().isOk());
    }

    private void startedBefore(String time) {
        jdbc.sql("ALTER TABLE cs_trips DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE cs_trips SET started_at = now() - ?::interval WHERE id = ?::uuid").params(time, trip).update();
        jdbc.sql("ALTER TABLE cs_trips ENABLE TRIGGER USER").update();
    }

    private static String point(int age, double latitude, double longitude) {
        return "{\"points\": [{\"ageMs\": %d, \"latitude\": %s, \"longitude\": %s, \"accuracyM\": 12.5}]}".formatted(age, latitude, longitude);
    }

    private ResultActions send(int age, double latitude, double longitude) throws Exception {
        return as(owner, post(MINE + "/" + trip + "/location").content(point(age, latitude, longitude)));
    }

    private void at(String name) throws Exception {
        record Spot(double latitude, double longitude) {}
        var spot = jdbc.sql("SELECT ST_Y(geo::geometry) AS latitude, ST_X(geo::geometry) AS longitude FROM locations WHERE id = ?::uuid").param(place(name)).query(Spot.class).single();
        send(0, spot.latitude(), spot.longitude()).andExpect(status().isOk());
    }

    private ResultActions track() throws Exception {
        return as(passenger, get(BOOKINGS + "/" + id + "/tracking")).andExpect(status().isOk());
    }

    private <T> T read(String path, Class<T> type) throws Exception {
        return type.cast(JsonPath.read(track().andReturn().getResponse().getContentAsString(), path));
    }

    private String share() throws Exception {
        return JsonPath.read(as(passenger, post(BOOKINGS + "/" + id + "/share")).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$.link");
    }

    private static String token(String link) {
        return link.substring(link.indexOf('#') + 1);
    }

    private ResultActions follow(String token) throws Exception {
        return mvc.perform(post("/api/v1/car-sharing/shared-trip").contentType(MediaType.APPLICATION_JSON).content("{\"token\": \"" + token + "\"}"));
    }

    private boolean live(String kind, String one) {
        var key = UUID.fromString(one);
        return sources.stream().filter(source -> source.kind().equals(kind)).findFirst().orElseThrow().now(Set.of(key)).containsKey(key);
    }

    private int points() {
        return jdbc.sql("SELECT count(*) FROM cs_locations WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single();
    }
}
