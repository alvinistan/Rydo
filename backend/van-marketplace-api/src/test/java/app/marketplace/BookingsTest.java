package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.bookings.Bookings;
import app.marketplace.common.security.SecretBox;
import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.ResultActions;

/** Seats from choosing them to the ticket, with everything that can go wrong with the payment. */
class BookingsTest extends CompanySteps {

    private static final Instant MORNING = TODAY.plusDays(10).atTime(LocalTime.of(9, 0)).atZone(ZoneId.of("Asia/Colombo")).toInstant();

    private static final String PAY = "{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}";

    @Autowired
    Bookings bookings;

    @Autowired
    SecretBox secrets;

    private String trip;
    private String pickup;
    private String dropoff;
    private Person passenger;

    @BeforeEach
    void aTripOnSale() throws Exception {
        approvedCompany(owner);
        var van = approvedVehicle(owner);
        var driver = approvedDriver(owner, person("PASSENGER"));
        var body = """
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": [], "vehicleId": "%s", "mode": "FLEXIBLE",
                 "seatPrice": 4800, "wholeVehiclePrice": 65000, "acceptsTransfers": true}""".formatted(place("Colombo"), place("Jaffna"), MORNING, MORNING.plusSeconds(8 * 3600), van);
        trip = read(as(owner, post("/api/v1/trips").content(body)).andExpect(status().isCreated()), "$.id");
        as(owner, post("/api/v1/trips/" + trip + "/publish").content("{\"driverId\": \"%s\"}".formatted(driver))).andExpect(status().isOk());
        pickup = stop("PICKUP");
        dropoff = stop("DROPOFF");
        passenger = person("PASSENGER");
    }

    // ---- the normal way

    @Test
    void aPaidBookingSellsTheSeatsAndGivesTickets() throws Exception {
        var id = read(book(passenger, 3, 4).andExpect(status().isCreated()).andExpect(jsonPath("$.reference", startsWith("BK-")))
                .andExpect(jsonPath("$.status").value("PENDING_PAYMENT")).andExpect(jsonPath("$.fare").value(9600)).andExpect(jsonPath("$.heldUntil").exists())
                .andExpect(jsonPath("$.registrationNumber").doesNotExist()).andExpect(jsonPath("$.driver").doesNotExist())
                .andExpect(jsonPath("$.refundSteps[0].hoursBefore").value(72)).andExpect(jsonPath("$.passengers", hasSize(2))), "$.id");
        assertThat(seat(3)).isEqualTo("HELD");
        assertThat(lockedMode()).isNull();
        as(passenger, get("/api/v1/bookings/" + id + "/tickets")).andExpect(jsonPath("$", hasSize(0)));

        var payment = pay(passenger, id);
        as(passenger, get("/api/v1/payments/" + payment)).andExpect(jsonPath("$.status").value("INITIATED")).andExpect(jsonPath("$.test").value(true));
        assertThat(pay(passenger, id)).as("asking twice").isEqualTo(payment);
        result(passenger, payment, true).andExpect(jsonPath("$.status").value("SUCCESS"));

        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.heldUntil").doesNotExist())
                .andExpect(jsonPath("$.registrationNumber").exists()).andExpect(jsonPath("$.driver").value("R. Nathan"));
        assertThat(seat(3)).isEqualTo("BOOKED");
        assertThat(lockedMode()).isEqualTo("SEAT_ONLY");
        assertThat(SENT.get(passenger.phone())).contains("Colombo - Jaffna", "is confirmed");
        assertThat(jdbc.sql("SELECT to_status FROM status_history WHERE entity_id = ?::uuid ORDER BY id").param(id).query(String.class).list())
                .containsExactly("PENDING_PAYMENT", "CONFIRMED");

        var tickets = as(passenger, get("/api/v1/bookings/" + id + "/tickets")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].status").value("ISSUED"))
                .andReturn().getResponse().getContentAsString();
        String qr = JsonPath.read(tickets, "$[0].qr");
        assertThat(qr).startsWith("T1.");
        assertThat(jdbc.sql("SELECT count(*) FROM tickets WHERE token_hash LIKE '%' || ? || '%'").param(qr.substring(3)).query(Integer.class).single())
                .as("the code itself is not stored").isZero();

        release("VAN", trip).andExpect(status().isOk());
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].fare").value(4800)).andExpect(jsonPath("$[0].companyGets").value(4320.0))
                .andExpect(jsonPath("$[0].moved").doesNotExist());
        as(passenger, post("/api/v1/bookings/" + id + "/cancel")).andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
    }

    @Test
    void anUnpaidBookingCanBeGivenUp() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        as(passenger, post("/api/v1/bookings/" + id + "/cancel")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(seat(1)).isEqualTo("AVAILABLE");
        as(passenger, post("/api/v1/payments/initialize").content(PAY.formatted(id))).andExpect(jsonPath("$.code").value("BOOKING_NOT_PAYABLE"));
        book(person("PASSENGER"), 1).andExpect(status().isCreated());
    }

    @Test
    void nobodyPaysWithoutAcceptingThatTheVanMayChange() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        as(passenger, post("/api/v1/payments/initialize").content(PAY.formatted(id).replace("2026-12", "old"))).andExpect(jsonPath("$.code").value("NOTICE_NOT_ACCEPTED"));
        as(passenger, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\"}".formatted(id))).andExpect(jsonPath("$.code").value("NOTICE_NOT_ACCEPTED"));
        pay(passenger, id);
        assertThat(jdbc.sql("SELECT transfer_notice_version FROM bookings WHERE id = ?::uuid").param(id).query(String.class).single()).isEqualTo("2026-12");
    }

    // ---- one seat, one passenger

    @Test
    void fiftyPeopleWantTheSameSeat() throws Exception {
        var people = IntStream.range(0, 50).mapToObj(i -> person("PASSENGER")).toList();
        var answers = together(people.stream().<Callable<Integer>>map(person -> () -> book(person, 7).andReturn().getResponse().getStatus()).toList());
        assertThat(answers).filteredOn(answer -> answer == 201).hasSize(1);
        assertThat(answers).filteredOn(answer -> answer == 409).hasSize(49);
        assertThat(jdbc.sql("SELECT count(*) FROM bookings WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void overlappingGroupsDoNotBlockEachOther() throws Exception {
        var answers = together(IntStream.range(0, 20).<Callable<Integer>>mapToObj(i -> {
            var person = person("PASSENGER");
            return () -> (i % 2 == 0 ? book(person, 5, 6) : book(person, 6, 5)).andReturn().getResponse().getStatus();
        }).toList());
        assertThat(answers).filteredOn(answer -> answer == 201).hasSize(1);
        assertThat(answers).allMatch(answer -> answer == 201 || answer == 409);
    }

    @Test
    void aRequestSentTwiceMakesOneBooking() throws Exception {
        var key = UUID.randomUUID().toString();
        var ids = together(Collections.nCopies(8, () -> JsonPath.<String>read(
                bookWith(passenger, key, body(2)).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$.id")));
        assertThat(ids).hasSize(8).containsOnly(ids.getFirst());
        bookWith(passenger, key, body(3)).andExpect(jsonPath("$.code").value("KEY_REUSED"));
        bookWith(person("PASSENGER"), key, body(3)).andExpect(status().isCreated());
    }

    // ---- when the payment does not go well

    @Test
    void afterAFailedPaymentThePassengerCanTryAgain() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        var first = pay(passenger, id);
        result(passenger, first, false).andExpect(jsonPath("$.status").value("FAILED"));
        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("PENDING_PAYMENT"));
        assertThat(seat(1)).isEqualTo("HELD");
        var second = pay(passenger, id);
        assertThat(second).isNotEqualTo(first);
        result(passenger, second, true).andExpect(jsonPath("$.status").value("SUCCESS"));
        result(passenger, first, true).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        assertThat(jdbc.sql("SELECT count(*) FROM tickets WHERE booking_id = ?::uuid").param(id).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void seatsThatAreNotPaidInTimeAreFreeAgain() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        timeRunsOut(id);
        mvc.perform(get("/api/v1/trips/" + trip + "/offer")).andExpect(jsonPath("$.offer.freeSeats").value(14));
        bookings.expire();
        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("EXPIRED"));
        assertThat(seat(1)).isEqualTo("AVAILABLE");
    }

    @Test
    void lateMoneyConfirmsOnlyWhileTheSeatIsFree() throws Exception {
        var lucky = read(book(passenger, 1), "$.id");
        var luckyPayment = pay(passenger, lucky);
        timeRunsOut(lucky);
        bookings.expire();
        result(passenger, luckyPayment, true).andExpect(jsonPath("$.status").value("SUCCESS"));
        as(passenger, get("/api/v1/bookings/" + lucky)).andExpect(jsonPath("$.status").value("CONFIRMED"));

        var late = person("PASSENGER");
        var unlucky = read(book(late, 2), "$.id");
        var latePayment = pay(late, unlucky);
        timeRunsOut(unlucky);
        // Another passenger takes the seat before the cleaning job has run.
        var other = read(book(person("PASSENGER"), 2).andExpect(status().isCreated()), "$.id");
        result(late, latePayment, true).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        as(late, get("/api/v1/bookings/" + unlucky)).andExpect(jsonPath("$.status").value("PENDING_PAYMENT"));
        bookings.expire();
        as(late, get("/api/v1/bookings/" + unlucky)).andExpect(jsonPath("$.status").value("EXPIRED"));
        assertThat(jdbc.sql("SELECT h.booking_id::text FROM trip_seats s JOIN seat_holds h ON h.id = s.hold_id WHERE s.trip_id = ?::uuid AND s.seat_no = 2")
                .param(trip).query(String.class).single()).isEqualTo(other);
    }

    @Test
    void aRepeatedMessageOfTheProviderCountsOnce() throws Exception {
        var id = read(book(passenger, 1, 2), "$.id");
        var message = message(pay(passenger, id), "9600.00");
        var answers = together(Collections.nCopies(10, () -> webhook(message, sign(message)).andReturn().getResponse().getStatus()));
        assertThat(answers).containsOnly(204);
        assertThat(jdbc.sql("SELECT count(*) FROM payment_events e JOIN payments p ON p.id = e.payment_id WHERE p.booking_id = ?::uuid").param(id)
                .query(Integer.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM tickets WHERE booking_id = ?::uuid").param(id).query(Integer.class).single()).isEqualTo(2);
    }

    @Test
    void onlyTheProviderCanSayThatMoneyHasArrived() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        var payment = pay(passenger, id);
        var message = message(payment, "4800.00");
        webhook(message, "wrong").andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/payments/webhooks/sandbox").content(message)).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/payments/webhooks/other").header("X-Signature", sign(message)).content(message)).andExpect(status().isNotFound());
        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("PENDING_PAYMENT"));

        var less = message(payment, "48.00");
        webhook(less, sign(less)).andExpect(status().isNoContent());
        as(passenger, get("/api/v1/payments/" + payment)).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("PENDING_PAYMENT"));
    }

    // ---- what is refused

    @Test
    void wrongBookingsAreRefusedWithAReason() throws Exception {
        jdbc.sql("UPDATE trip_seats SET ladies_designated = true WHERE trip_id = ?::uuid AND seat_no = 1").param(trip).update();
        book(passenger, 1).andExpect(jsonPath("$.code").value("LADIES_SEAT"));
        book(passenger, 15).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        book(passenger, 2, 2).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        send(passenger, body(2).replace(pickup, dropoff)).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
        send(passenger, body(2).replace("+94775550142", "0775550142")).andExpect(status().isBadRequest());
        send(passenger, body().replace("[]", "[null]")).andExpect(status().isBadRequest());
        send(passenger, body()).andExpect(status().isBadRequest());
        as(passenger, post("/api/v1/bookings").content(body(2))).andExpect(status().isBadRequest());
        send(passenger, body(2).replace(trip, UUID.randomUUID().toString())).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/bookings")).andExpect(status().isUnauthorized());
        assertThat(jdbc.sql("SELECT count(*) FROM bookings WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isZero();
        send(passenger, body(1).replace("\"MALE\"", "\"FEMALE\"")).andExpect(status().isCreated());
    }

    @Test
    void nobodyCanHoldAWholeVanWithUnpaidBookings() throws Exception {
        for (int seat = 1; seat <= 3; seat++) {
            book(passenger, seat).andExpect(status().isCreated());
        }
        book(passenger, 4).andExpect(jsonPath("$.code").value("TOO_MANY_UNPAID"));
    }

    @Test
    void bookingsOfOthersStayHidden() throws Exception {
        var id = read(book(passenger, 1), "$.id");
        var payment = pay(passenger, id);
        var stranger = person("PASSENGER");
        as(stranger, get("/api/v1/bookings/" + id)).andExpect(status().isNotFound());
        as(stranger, get("/api/v1/bookings/" + id + "/tickets")).andExpect(status().isNotFound());
        as(stranger, post("/api/v1/bookings/" + id + "/cancel")).andExpect(status().isNotFound());
        as(stranger, get("/api/v1/payments/" + payment)).andExpect(status().isNotFound());
        result(stranger, payment, true).andExpect(status().isNotFound());
        as(stranger, post("/api/v1/payments/initialize").content(PAY.formatted(id))).andExpect(status().isNotFound());
        as(stranger, get("/api/v1/bookings")).andExpect(jsonPath("$", hasSize(0)));
        as(passenger, get("/api/v1/bookings")).andExpect(jsonPath("$", hasSize(1)));
        assertThat(as(stranger, get("/api/v1/trips/" + trip + "/passengers")).andReturn().getResponse().getStatus()).isIn(403, 404);
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(0)));
    }

    // ---- steps

    private String body(Integer... seats) {
        var people = List.of(seats).stream().map(seat -> "{\"seatNo\": %d, \"fullName\": \"Test Passenger\", \"phone\": \"+94775550142\", \"gender\": \"MALE\"}".formatted(seat))
                .collect(Collectors.joining(","));
        return """
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "passengers": [%s]}"""
                .formatted(trip, pickup, dropoff, people);
    }

    private ResultActions book(Person person, Integer... seats) throws Exception {
        return send(person, body(seats));
    }

    private ResultActions send(Person person, String body) throws Exception {
        return bookWith(person, UUID.randomUUID().toString(), body);
    }

    private ResultActions bookWith(Person person, String key, String body) throws Exception {
        return as(person, post("/api/v1/bookings").header("Idempotency-Key", key).content(body));
    }

    private String pay(Person person, String booking) throws Exception {
        return read(as(person, post("/api/v1/payments/initialize").content(PAY.formatted(booking))).andExpect(status().isOk()), "$.id");
    }

    private ResultActions result(Person person, String payment, boolean paid) throws Exception {
        return as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": %s}".formatted(paid)));
    }

    private static String message(String payment, String amount) {
        return "{\"eventId\": \"%s\", \"paymentId\": \"%s\", \"paid\": true, \"amount\": %s, \"currency\": \"LKR\"}".formatted(UUID.randomUUID(), payment, amount);
    }

    private String sign(String message) {
        return secrets.fingerprint("sandbox-payment:" + message);
    }

    private ResultActions webhook(String message, String signature) throws Exception {
        return mvc.perform(post("/api/v1/payments/webhooks/sandbox").header("X-Signature", signature).content(message));
    }

    private void timeRunsOut(String booking) {
        jdbc.sql("UPDATE seat_holds SET expires_at = now() - interval '1 second' WHERE booking_id = ?::uuid").param(booking).update();
    }

    private String seat(int number) {
        return jdbc.sql("SELECT state FROM trip_seats WHERE trip_id = ?::uuid AND seat_no = ?").params(trip, number).query(String.class).single();
    }

    private String lockedMode() {
        return jdbc.sql("SELECT coalesce(locked_mode, '') FROM trips WHERE id = ?::uuid").param(trip).query(String.class).optional().filter(mode -> !mode.isEmpty()).orElse(null);
    }

    private String stop(String kind) {
        return jdbc.sql("SELECT id::text FROM trip_stops WHERE trip_id = ?::uuid AND allows_pickup = ?").params(trip, kind.equals("PICKUP")).query(String.class).single();
    }

    private UUID place(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND geo IS NOT NULL").param(name).query(UUID.class).single();
    }

    private static String read(ResultActions answer, String path) throws Exception {
        return JsonPath.read(answer.andReturn().getResponse().getContentAsString(), path);
    }

    private static <T> List<T> together(List<? extends Callable<T>> calls) throws Exception {
        try (var threads = Executors.newFixedThreadPool(calls.size())) {
            var answers = new ArrayList<T>();
            for (var answer : threads.invokeAll(calls)) {
                answers.add(answer.get());
            }
            return answers;
        }
    }
}
