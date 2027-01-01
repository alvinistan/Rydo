package app.marketplace;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor;
import org.springframework.test.web.servlet.ResultActions;

/** Trips on sale and passengers who pay for them. */
abstract class TravelSteps extends CompanySteps {

    static final ZoneId ZONE = ZoneId.of("Asia/Colombo");

    @Autowired
    ScheduledAnnotationBeanPostProcessor schedule;

    void run(String task) {
        schedule.getScheduledTasks().stream().filter(one -> one.toString().endsWith(task)).findFirst().orElseThrow().getTask().getRunnable().run();
    }

    String trip(Person company, Instant departs, int price, boolean open, String from, String to) throws Exception {
        approvedCompany(company);
        return onSale(company, departs, price, open, from, to);
    }

    String secondTrip(Person company, Instant departs, int price) throws Exception {
        return onSale(company, departs, price, true, "Colombo", "Jaffna");
    }

    String onSale(Person company, Instant departs, int price, boolean open, String from, String to) throws Exception {
        var van = approvedVehicle(company);
        var driver = approvedDriver(company, person("PASSENGER"));
        var id = read(as(company, post("/api/v1/trips").content("""
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": [], "vehicleId": "%s", "mode": "FLEXIBLE",
                 "seatPrice": %d, "wholeVehiclePrice": 65000, "acceptsTransfers": %s}"""
                .formatted(place(from), place(to), departs, departs.plusSeconds(8 * 3600), van, price, open))).andExpect(status().isCreated()), "$.id");
        as(company, post("/api/v1/trips/" + id + "/publish").content("{\"driverId\": \"%s\"}".formatted(driver))).andExpect(status().isOk());
        return id;
    }

    String body(String trip, boolean woman, Integer... seats) {
        var people = List.of(seats).stream().map(seat -> "{\"seatNo\": %d, \"fullName\": \"Test Passenger\", \"phone\": \"+94775550142\", \"gender\": \"%s\"}".formatted(seat, woman ? "FEMALE" : "MALE"))
                .collect(Collectors.joining(","));
        return "{\"tripId\": \"%s\", \"pickupStopId\": \"%s\", \"dropoffStopId\": \"%s\", \"passengers\": [%s]}".formatted(trip, stop(trip, true), stop(trip, false), people);
    }

    String hold(Person person, String trip, boolean woman, Integer... seats) throws Exception {
        return read(as(person, post("/api/v1/bookings").header("Idempotency-Key", UUID.randomUUID().toString()).content(body(trip, woman, seats))).andExpect(status().isCreated()), "$.id");
    }

    String paid(Person person, String trip, boolean woman, Integer... seats) throws Exception {
        var id = hold(person, trip, woman, seats);
        pay(person, id);
        return id;
    }

    void pay(Person person, String id) throws Exception {
        var payment = read(as(person, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}".formatted(id))), "$.id");
        as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("SUCCESS"));
    }

    /** The trip of this booking leaves in so many minutes. */
    void leavesIn(String booking, int minutes) {
        jdbc.sql("""
                UPDATE trips SET departs_at = x.at, arrives_at = x.at + interval '8 hours', occupied = tstzrange(x.at, x.at + interval '8 hours 30 minutes')
                FROM (SELECT now() + make_interval(mins => ?) AS at) x WHERE id = (SELECT trip_id FROM bookings WHERE id = ?::uuid)
                """).params(minutes, booking).update();
    }

    /** The trip of this booking leaves, and ends. */
    void drive(String booking) throws Exception {
        leavesIn(booking, -1);
        var trip = jdbc.sql("SELECT trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
        for (var step : List.of("start", "complete")) {
            as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/" + step)).andExpect(status().isOk());
        }
    }

    /** The login of the person who drives the trip. */
    Person driverOf(String trip) {
        var driver = jdbc.sql("""
                SELECT u.id, u.phone FROM trip_assignments a JOIN drivers d ON d.id = a.driver_id JOIN users u ON u.id = d.user_id
                WHERE a.trip_id = ?::uuid AND a.status NOT IN ('REPLACED','RELEASED')
                """).param(trip).query((row, n) -> new Person(row.getObject("id", UUID.class), row.getString("phone"), null)).single();
        return new Person(driver.id(), driver.phone(), tokens.issue(driver.id(), List.of("PASSENGER", "DRIVER")));
    }

    List<String> tickets(Person person, String id) throws Exception {
        return JsonPath.read(as(person, get("/api/v1/bookings/" + id + "/tickets")).andReturn().getResponse().getContentAsString(), "$[*].qr");
    }

    int booked(String trip) {
        return jdbc.sql("SELECT count(*) FROM trip_seats WHERE trip_id = ?::uuid AND state = 'BOOKED'").param(trip).query(Integer.class).single();
    }

    String tripStatus(String trip) {
        return jdbc.sql("SELECT status FROM trips WHERE id = ?::uuid").param(trip).query(String.class).single();
    }

    String stop(String trip, boolean pickup) {
        return jdbc.sql("SELECT id::text FROM trip_stops WHERE trip_id = ?::uuid AND allows_pickup = ?").params(trip, pickup).query(String.class).single();
    }

    UUID place(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND geo IS NOT NULL").param(name).query(UUID.class).single();
    }

    static String read(ResultActions answer, String path) throws Exception {
        return JsonPath.read(answer.andReturn().getResponse().getContentAsString(), path);
    }

    static <T> List<T> together(List<? extends Callable<T>> calls) throws Exception {
        try (var threads = Executors.newFixedThreadPool(calls.size())) {
            var answers = new ArrayList<T>();
            for (var answer : threads.invokeAll(calls)) {
                answers.add(answer.get());
            }
            return answers;
        }
    }
}
