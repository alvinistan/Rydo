package app.marketplace;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.Arrays;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.test.web.servlet.ResultActions;

/** A shared trip on sale and somebody who wants to travel. */
abstract class CarBookingSteps extends CarTripSteps {

    static final String BOOKINGS = "/api/v1/car-sharing/bookings";

    @Autowired
    ApplicationContext context;

    String trip;
    Person passenger;

    @BeforeEach
    void aTripOnSale() throws Exception {
        trip = draft(3, 3);
        publish(trip).andExpect(status().isOk());
        passenger = person("PASSENGER");
    }

    // ---- steps

    static String key() {
        return UUID.randomUUID().toString();
    }

    /** 0 is Colombo, 1 Vavuniya and 2 Jaffna. */
    String stop(int number) {
        return jdbc.sql("SELECT id::text FROM cs_trip_stops WHERE trip_id = ?::uuid ORDER BY stop_no OFFSET ? LIMIT 1").params(trip, number).query(String.class).single();
    }

    String input(int price, int... seats) {
        return """
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "seatPrice": %d, "passengers": [%s]}"""
                .formatted(trip, stop(0), stop(2), price, Arrays.stream(seats).mapToObj("""
                        {"seatNo": %1$d, "fullName": "Passenger %1$d", "phone": "+9477123450%1$d", "gender": "MALE"}"""::formatted).collect(Collectors.joining(",")));
    }

    ResultActions send(Person person, String key, String body) throws Exception {
        return as(person, post(BOOKINGS).header("Idempotency-Key", key).content(body));
    }

    ResultActions book(Person person, String key, int... seats) throws Exception {
        return send(person, key, input(4500, seats));
    }

    String held(Person person, int... seats) throws Exception {
        return id(book(person, key(), seats).andExpect(status().isCreated()));
    }

    ResultActions booking(Person person, String id) throws Exception {
        return as(person, get(BOOKINGS + "/" + id));
    }

    /** Cancels with the refund that is right at this moment. */
    ResultActions giveBack(Person person, String id) throws Exception {
        Number refund = JsonPath.read(booking(person, id).andReturn().getResponse().getContentAsString(), "$.cancellation.refund");
        return as(person, post(BOOKINGS + "/" + id + "/cancel").content("{\"refund\": %s}".formatted(refund)));
    }

    static String payFor(String booking) {
        return "{\"bookingId\": \"%s\", \"service\": \"CAR_SHARING\"}".formatted(booking);
    }

    String pay(Person person, String booking) throws Exception {
        return id(as(person, post("/api/v1/payments/initialize").content(payFor(booking))).andExpect(status().isOk()));
    }

    ResultActions finish(Person person, String payment, boolean paid) throws Exception {
        return as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": %s}".formatted(paid)));
    }

    /** Moves the trip, as if time had passed. */
    void departs(String in) {
        jdbc.sql("ALTER TABLE cs_trips DISABLE TRIGGER USER").update();
        jdbc.sql("UPDATE cs_trips SET departs_at = now() + ?::interval, arrives_at = now() + ?::interval + interval '8 hours' WHERE id = ?::uuid").params(in, in, trip).update();
        jdbc.sql("ALTER TABLE cs_trips ENABLE TRIGGER USER").update();
    }

    String paid(Person person, int... seats) throws Exception {
        var id = held(person, seats);
        finish(person, pay(person, id), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        return id;
    }

    static String id(ResultActions answer) throws Exception {
        return JsonPath.read(answer.andReturn().getResponse().getContentAsString(), "$.id");
    }

    /** The database keeps the end of the hold as it was promised, so its guard sleeps for a moment. */
    void runOut(String booking) {
        jdbc.sql("ALTER TABLE cs_bookings DISABLE TRIGGER cs_booking_checked").update();
        jdbc.sql("UPDATE cs_bookings SET hold_expires_at = now() - interval '1 second' WHERE id = ?::uuid").param(booking).update();
        jdbc.sql("ALTER TABLE cs_bookings ENABLE TRIGGER cs_booking_checked").update();
    }
}
