package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.ResultActions;

/** Seats in a shared car, from choosing them to the ticket, with everything that can go wrong with the payment. */
class CarBookingsTest extends CarTripSteps {

    private static final String BOOKINGS = "/api/v1/car-sharing/bookings";

    @Autowired
    ApplicationContext context;

    private String trip;
    private Person passenger;

    @BeforeEach
    void aTripOnSale() throws Exception {
        trip = draft(3, 3);
        publish(trip).andExpect(status().isOk());
        passenger = person("PASSENGER");
    }

    @Test
    void aPaidBookingGetsItsSeatsAndOneTicket() throws Exception {
        var plate = jdbc.sql("SELECT registration_number FROM vehicles WHERE id = ?::uuid").param(car).query(String.class).single();
        var id = held(passenger, 1, 3);
        booking(passenger, id).andExpect(jsonPath("$.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.reference", startsWith("CS-")))
                .andExpect(jsonPath("$.passengers", hasSize(2))).andExpect(jsonPath("$.fare").value(9000)).andExpect(jsonPath("$.fee").value(0))
                .andExpect(jsonPath("$.total").value(9000)).andExpect(jsonPath("$.heldUntil").exists()).andExpect(jsonPath("$.owner").value("R. Nathan"))
                .andExpect(jsonPath("$.registrationNumber").doesNotExist()).andExpect(jsonPath("$.ownerPhone").doesNotExist())
                .andExpect(jsonPath("$.ticket").doesNotExist()).andExpect(jsonPath("$.freeCancellationHours").value(24));
        // Others see at once that only one seat is left. The owner sees that somebody is paying, but not who.
        find(3, 1).andExpect(jsonPath("$[0].freeSeats").value(1)).andExpect(jsonPath("$[0].seats").value(3));
        find(3, 2).andExpect(jsonPath("$", hasSize(0)));
        trip(trip).andExpect(jsonPath("$.heldSeats").value(2)).andExpect(jsonPath("$.bookedSeats").value(0));
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(0)));

        var payment = pay(passenger, id);
        as(passenger, get("/api/v1/payments/" + payment)).andExpect(jsonPath("$.service").value("CAR_SHARING")).andExpect(jsonPath("$.bookingId").value(id));
        finish(passenger, payment, true).andExpect(jsonPath("$.status").value("SUCCESS"));
        booking(passenger, id).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.registrationNumber").value(plate))
                .andExpect(jsonPath("$.ownerPhone").value(owner.phone())).andExpect(jsonPath("$.ticket.qr", startsWith("C1.")))
                .andExpect(jsonPath("$.ticket.status").value("ISSUED")).andExpect(jsonPath("$.heldUntil").doesNotExist());
        trip(trip).andExpect(jsonPath("$.heldSeats").value(0)).andExpect(jsonPath("$.bookedSeats").value(2));
        as(owner, get(MINE + "/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].fullName").value("Passenger 1"))
                .andExpect(jsonPath("$[0].phone").value("+94771234501")).andExpect(jsonPath("$[0].pickup.place.nameEn").value("Colombo"));
        assertThat(jdbc.sql("SELECT count(*) FROM payments WHERE cs_booking_id = ?::uuid AND booking_id IS NULL AND status = 'SUCCESS'").param(id)
                .query(Integer.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT string_agg(to_status, ',' ORDER BY id) FROM status_history WHERE entity_type = 'CAR_BOOKING' AND entity_id = ?::uuid").param(id)
                .query(String.class).single()).isEqualTo("PENDING_PAYMENT,CONFIRMED");
        assertThat(SENT.get(passenger.phone())).contains(plate).contains("Colombo - Jaffna");
        assertThat(SENT.get(owner.phone())).contains("Colombo - Jaffna");
        as(passenger, get("/api/v1/bookings")).andExpect(jsonPath("$", hasSize(0)));
        as(passenger, post(BOOKINGS + "/" + id + "/cancel")).andExpect(jsonPath("$.code").value("REFUNDS_NOT_READY"));
    }

    @Test
    void oneSeatIsNeverSoldTwice() throws Exception {
        var people = new ArrayList<Person>();
        for (int i = 0; i < 12; i++) {
            people.add(person("PASSENGER"));
        }
        try (var pool = Executors.newFixedThreadPool(12)) {
            var answers = pool.invokeAll(people.stream().<Callable<Integer>>map(person -> () -> book(person, key(), 2).andReturn().getResponse().getStatus()).toList());
            var codes = new ArrayList<Integer>();
            for (var answer : answers) {
                codes.add(answer.get());
            }
            assertThat(codes).containsOnly(201, 409).containsOnlyOnce(201);
        }
        // A group gets all its seats or none.
        book(passenger, key(), 1, 2).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("SEAT_TAKEN"));
        find(3, 2).andExpect(jsonPath("$[0].freeSeats").value(2));
    }

    @Test
    void theSameRequestTwiceMakesOneBooking() throws Exception {
        var key = key();
        var id = id(book(passenger, key, 1));
        assertThat(id(book(passenger, key, 1))).isEqualTo(id);
        book(passenger, key, 2).andExpect(jsonPath("$.code").value("KEY_REUSED"));
        assertThat(pay(passenger, id)).isEqualTo(pay(passenger, id));
        as(passenger, get(BOOKINGS)).andExpect(jsonPath("$", hasSize(1)));
    }

    @Test
    void seatsThatNobodyPaysAreFreeAgain() throws Exception {
        var late = held(passenger, 1);
        var payment = pay(passenger, late);
        runOut(late);
        find(3, 3).andExpect(jsonPath("$[0].freeSeats").value(3));
        as(passenger, post("/api/v1/payments/initialize").content(payFor(late))).andExpect(jsonPath("$.code").value("BOOKING_NOT_PAYABLE"));
        ReflectionTestUtils.invokeMethod(context.getBean("carBookings"), "expire");
        booking(passenger, late).andExpect(jsonPath("$.status").value("EXPIRED"));
        // The money comes after all, and the seat is still free.
        finish(passenger, payment, true).andExpect(jsonPath("$.status").value("SUCCESS"));
        booking(passenger, late).andExpect(jsonPath("$.status").value("CONFIRMED"));

        // This time somebody else was faster.
        var second = held(passenger, 2);
        var tooLate = pay(passenger, second);
        runOut(second);
        var other = person("PASSENGER");
        held(other, 2);
        finish(passenger, tooLate, true).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        booking(passenger, second).andExpect(jsonPath("$.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.ticket").doesNotExist());

        var reference = jdbc.sql("SELECT reference FROM cs_bookings WHERE id = ?::uuid").param(second).query(String.class).single();
        // The money goes back, and the books name the shared car.
        as(admin, get("/api/v1/admin/refunds")).andExpect(jsonPath("$[?(@.booking == '%s')].reason".formatted(reference)).value("PAID_TOO_LATE"));
        ReflectionTestUtils.invokeMethod(context.getBean("refunds"), "send");
        as(passenger, get("/api/v1/payments/" + tooLate)).andExpect(jsonPath("$.status").value("REFUNDED"));
        assertThat(jdbc.sql("SELECT account || ' ' || sum(amount) FROM ledger_entries WHERE cs_booking_id = ?::uuid GROUP BY account ORDER BY account").param(second)
                .query(String.class).list()).containsExactly("CUSTOMER_PREPAYMENT 0.00", "PASSENGER_REFUNDS 0.00", "PROVIDER_CLEARING 0.00");
    }

    @Test
    void aFailedPaymentCanBeRepeatedAndABookingGivenUp() throws Exception {
        var id = held(passenger, 1);
        finish(passenger, pay(passenger, id), false).andExpect(jsonPath("$.status").value("FAILED"));
        finish(passenger, pay(passenger, id), true).andExpect(jsonPath("$.status").value("SUCCESS"));
        var given = held(passenger, 2);
        var payment = pay(passenger, given);
        as(passenger, post(BOOKINGS + "/" + given + "/cancel")).andExpect(jsonPath("$.status").value("CANCELLED"));
        find(3, 1).andExpect(jsonPath("$[0].freeSeats").value(2));
        finish(passenger, payment, true).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        as(passenger, post(BOOKINGS + "/" + given + "/cancel")).andExpect(jsonPath("$.code").value("BOOKING_STATUS_WRONG"));
    }

    @Test
    void wrongBookingsAreRefused() throws Exception {
        book(owner, key(), 1).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("OWN_TRIP"));
        book(passenger, key(), 4).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        book(passenger, key(), 1, 1).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        send(passenger, key(), input(4500, 1).replace(stop(0), stop(2))).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 4800, \"negotiable\": true}")).andExpect(status().isOk());
        send(passenger, key(), input(4500, 1)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("PRICE_CHANGED"));
        send(passenger, key(), input(4800, 1)).andExpect(status().isCreated());
        open(false);
        send(passenger, key(), input(4800, 2)).andExpect(jsonPath("$.code").value("CAR_SHARING_CLOSED"));
        open(true);
        mvc.perform(post(BOOKINGS)).andExpect(status().isUnauthorized());
    }

    @Test
    void aTripForWomenAsksForIt() throws Exception {
        trip = JsonPath.read(create(journey(3, 4500).replace("NO_SMOKING", "WOMEN_ONLY"), at(5)).andReturn().getResponse().getContentAsString(), "$[0].id");
        publish(trip).andExpect(status().isOk());
        send(passenger, key(), input(4500, 1)).andExpect(jsonPath("$.code").value("WOMEN_ONLY"));
        send(passenger, key(), input(4500, 1).replace("\"allWomen\": false", "\"allWomen\": true")).andExpect(status().isCreated());
    }

    @Test
    void nobodySeesOrPaysTheBookingOfAnotherPerson() throws Exception {
        var id = held(passenger, 1);
        var payment = pay(passenger, id);
        var stranger = person("PASSENGER");
        booking(stranger, id).andExpect(status().isNotFound());
        as(stranger, post(BOOKINGS + "/" + id + "/cancel")).andExpect(status().isNotFound());
        as(stranger, post("/api/v1/payments/initialize").content(payFor(id))).andExpect(status().isNotFound());
        as(stranger, get("/api/v1/payments/" + payment)).andExpect(status().isNotFound());
        finish(stranger, payment, true).andExpect(status().isNotFound());
        as(passenger, get(MINE + "/" + trip + "/passengers")).andExpect(status().is4xxClientError());
        // Without its service, the number means a van booking, and there is none.
        as(passenger, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\"}".formatted(id))).andExpect(status().isNotFound());
    }

    @Test
    void theOwnerCannotTakeBackWhatIsBooked() throws Exception {
        var paid = held(passenger, 3);
        finish(passenger, pay(passenger, paid), true);
        as(owner, put(MINE + "/" + trip + "/seats").content("{\"seats\": 1}")).andExpect(jsonPath("$.seats").value(1));
        as(passenger, get(SEARCH + "/" + trip)).andExpect(jsonPath("$.offer.freeSeats").value(0)).andExpect(jsonPath("$.seats[2].offered").value(true))
                .andExpect(jsonPath("$.seats[0].offered").value(false));
        as(owner, put(MINE + "/" + trip + "/seats").content("{\"seats\": 3}")).andExpect(jsonPath("$.seats").value(3));
        held(person("PASSENGER"), 1);
        as(owner, put(MINE + "/" + trip + "/seats").content("{\"seats\": 1}")).andExpect(jsonPath("$.code").value("CAR_TRIP_SEATS_BOOKED"));
        as(owner, post(MINE + "/" + trip + "/unpublish")).andExpect(jsonPath("$.code").value("TRIP_HAS_BOOKINGS"));
        as(owner, post(MINE + "/" + trip + "/cancel")).andExpect(jsonPath("$.code").value("REFUNDS_NOT_READY"));
        as(owner, put(MINE + "/" + trip + "/price").content("{\"seatPrice\": 5000, \"negotiable\": true}")).andExpect(status().isOk());
        booking(passenger, paid).andExpect(jsonPath("$.seatPrice").value(4500));
    }

    @Test
    void cancellingATripEndsWhatIsNotPaid() throws Exception {
        var id = held(passenger, 1);
        as(owner, post(MINE + "/" + trip + "/cancel")).andExpect(jsonPath("$.status").value("CANCELLED"));
        booking(passenger, id).andExpect(jsonPath("$.status").value("CANCELLED"));
    }

    @Test
    void aBookedDayOfAWeeklyTripStaysAsItIs() throws Exception {
        var plan = plan("[" + day(6).getDayOfWeek().getValue() + "]", day(1), null);
        trip = jdbc.sql("SELECT id::text FROM cs_trips WHERE plan_id = ?::uuid AND service_date = ?").params(plan, day(6)).query(String.class).single();
        held(passenger, 1);
        as(owner, put(PLANS + "/" + plan).content(planInput("[" + day(6).getDayOfWeek().getValue() + "]", day(1), null).replace("07:00", "09:00")))
                .andExpect(status().isOk());
        trip(trip).andExpect(jsonPath("$.departsAt").value(at(6).toString())).andExpect(jsonPath("$.status").value("PUBLISHED"));
        assertThat(jdbc.sql("SELECT count(*) FROM cs_trips WHERE plan_id = ?::uuid AND departs_at = ?::timestamptz").params(plan, at(13).plusSeconds(7200).toString())
                .query(Integer.class).single()).isEqualTo(1);
    }

    // ---- steps

    private static String key() {
        return UUID.randomUUID().toString();
    }

    /** 0 is Colombo, 1 Vavuniya and 2 Jaffna. */
    private String stop(int number) {
        return jdbc.sql("SELECT id::text FROM cs_trip_stops WHERE trip_id = ?::uuid ORDER BY stop_no OFFSET ? LIMIT 1").params(trip, number).query(String.class).single();
    }

    private String input(int price, int... seats) {
        return """
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "seatPrice": %d, "allWomen": false, "passengers": [%s]}"""
                .formatted(trip, stop(0), stop(2), price, Arrays.stream(seats).mapToObj("""
                        {"seatNo": %1$d, "fullName": "Passenger %1$d", "phone": "+9477123450%1$d"}"""::formatted).collect(Collectors.joining(",")));
    }

    private ResultActions send(Person person, String key, String body) throws Exception {
        return as(person, post(BOOKINGS).header("Idempotency-Key", key).content(body));
    }

    private ResultActions book(Person person, String key, int... seats) throws Exception {
        return send(person, key, input(4500, seats));
    }

    private String held(Person person, int... seats) throws Exception {
        return id(book(person, key(), seats).andExpect(status().isCreated()));
    }

    private ResultActions booking(Person person, String id) throws Exception {
        return as(person, get(BOOKINGS + "/" + id));
    }

    private static String payFor(String booking) {
        return "{\"bookingId\": \"%s\", \"service\": \"CAR_SHARING\"}".formatted(booking);
    }

    private String pay(Person person, String booking) throws Exception {
        return id(as(person, post("/api/v1/payments/initialize").content(payFor(booking))).andExpect(status().isOk()));
    }

    private ResultActions finish(Person person, String payment, boolean paid) throws Exception {
        return as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": %s}".formatted(paid)));
    }

    private static String id(ResultActions answer) throws Exception {
        return JsonPath.read(answer.andReturn().getResponse().getContentAsString(), "$.id");
    }

    /** The database keeps the end of the hold as it was promised, so its guard sleeps for a moment. */
    private void runOut(String booking) {
        jdbc.sql("ALTER TABLE cs_bookings DISABLE TRIGGER cs_booking_checked").update();
        jdbc.sql("UPDATE cs_bookings SET hold_expires_at = now() - interval '1 second' WHERE id = ?::uuid").param(booking).update();
        jdbc.sql("ALTER TABLE cs_bookings ENABLE TRIGGER cs_booking_checked").update();
    }
}
