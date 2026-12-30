package app.marketplace;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.test.web.servlet.ResultActions;

/** An open Car Sharing service with one owner and one approved car. */
abstract class CarTripSteps extends CompanySteps {

    static final String MINE = "/api/v1/car-sharing/owner/trips";
    static final String PLANS = "/api/v1/car-sharing/owner/plans";
    static final String SEARCH = "/api/v1/car-sharing/trips";

    String car;

    @BeforeEach
    void anOpenServiceWithOneCar() throws Exception {
        approvedCarOwner(owner);
        car = approvedCar(owner, 3);
        for (var kind : List.of("LEGAL", "INSURANCE")) {
            as(admin, post("/api/v1/admin/car-sharing/approvals").content("""
                    {"kind": "%s", "approvedBy": "Test Office", "document": "Letter number 12345", "validFrom": "%s", "validUntil": "%s"}"""
                    .formatted(kind, TODAY, TODAY.plusDays(60)))).andExpect(status().isCreated());
        }
        open(true);
    }

    @AfterEach
    void closeAgain() {
        jdbc.sql("UPDATE cs_bookings SET status = 'CANCELLED', cancelled_at = now() WHERE status IN ('PENDING_PAYMENT','CONFIRMED')").update();
        jdbc.sql("UPDATE cs_trips SET status = 'CANCELLED' WHERE status IN ('DRAFT','PUBLISHED')").update();
        jdbc.sql("INSERT INTO cs_openings (open, changed_by) VALUES (false, ?)").param(admin.id()).update();
        jdbc.sql("UPDATE cs_approvals SET ended_at = now(), ended_by = ?, end_reason = 'Test over' WHERE ended_at IS NULL").param(admin.id()).update();
    }

    // ---- steps

    void open(boolean open) throws Exception {
        as(admin, put("/api/v1/admin/car-sharing/opening").content("{\"open\": " + open + "}")).andExpect(status().isOk());
    }

    String journey(int seats, int price) {
        return """
                {"fromId": "%s", "toId": "%s", "minutes": 450, "stops": [{"placeId": "%s", "pickup": true, "dropoff": true, "minutes": 270}], "vehicleId": "%s",
                 "seats": %d, "seatPrice": %d, "negotiable": true, "detourKm": 5, "bags": 1, "bagKg": 20, "wishes": ["NO_SMOKING"]}"""
                .formatted(place("Colombo"), place("Jaffna"), place("Vavuniya"), car, seats, price);
    }

    ResultActions create(String journey, Instant departsAt) throws Exception {
        return as(owner, post(MINE).content("{\"journey\": %s, \"departsAt\": \"%s\"}".formatted(journey, departsAt)));
    }

    String draft(int day, int seats) throws Exception {
        return JsonPath.read(create(journey(seats, 4500), at(day)).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$[0].id");
    }

    ResultActions publish(String id) throws Exception {
        return as(owner, post(MINE + "/" + id + "/publish"));
    }

    ResultActions trip(String id) throws Exception {
        return as(owner, get(MINE + "/" + id));
    }

    ResultActions choices(int day) throws Exception {
        return as(owner, get("/api/v1/car-sharing/owner/trip-choices").param("departsAt", at(day).toString()).param("arrivesAt", at(day).plusSeconds(27_000).toString()))
                .andExpect(status().isOk());
    }

    String planInput(String weekdays, LocalDate from, LocalDate until) {
        return "{\"journey\": %s, \"weekdays\": %s, \"leaves\": \"07:00\", \"startsOn\": \"%s\"%s}"
                .formatted(journey(3, 4500), weekdays, from, until == null ? "" : ", \"endsOn\": \"" + until + "\"");
    }

    String plan(String weekdays, LocalDate from, LocalDate until) throws Exception {
        return JsonPath.read(as(owner, post(PLANS).content(planInput(weekdays, from, until))).andExpect(status().isCreated()).andReturn().getResponse()
                .getContentAsString(), "$.id");
    }

    ResultActions days(String plan) throws Exception {
        return as(owner, get(PLANS + "/" + plan)).andExpect(status().isOk());
    }

    /** Without a login. */
    ResultActions find(int day, int people) throws Exception {
        return search("Colombo", "Jaffna", day, people);
    }

    ResultActions search(String from, String to, int day, int people) throws Exception {
        return mvc.perform(get(SEARCH).param("from", place(from)).param("to", place(to)).param("date", day(day).toString()).param("passengers", "" + people));
    }

    int occupancies(String trip) {
        return jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single();
    }

    String driver() {
        return jdbc.sql("SELECT id::text FROM drivers WHERE user_id = ?").param(owner.id()).query(String.class).single();
    }

    String place(String name) {
        return jdbc.sql("SELECT id::text FROM locations WHERE name_en = ? AND location_type = 'TOWN'").param(name).query(String.class).single();
    }

    static LocalDate day(int fromToday) {
        return TODAY.plusDays(fromToday);
    }

    static Instant at(int day) {
        return day(day).atTime(7, 0).atZone(ZoneId.of("Asia/Colombo")).toInstant();
    }
}
