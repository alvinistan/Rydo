package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor;
import org.springframework.test.web.servlet.ResultActions;

/** Nila Travels has two passengers and Jana Travels has free seats on the same route and day. */
class TransfersTest extends CompanySteps {

    private static final ZoneId ZONE = ZoneId.of("Asia/Colombo");

    @Autowired
    ScheduledAnnotationBeanPostProcessor schedule;

    private Person jana;
    private Person priya;
    private Instant evening;
    private String nilaTrip;
    private String janaTrip;
    private String booking;

    @BeforeEach
    void twoTrips() throws Exception {
        jana = person("PASSENGER");
        evening = TODAY.plusDays(ThreadLocalRandom.current().nextInt(15, 150)).atTime(LocalTime.of(12, 0)).atZone(ZONE).toInstant();
        nilaTrip = trip(owner, evening, 4800, true, "Colombo", "Jaffna");
        janaTrip = trip(jana, evening.plusSeconds(1800), 4000, true, "Colombo", "Jaffna");
        priya = person("PASSENGER");
        booking = paid(priya, nilaTrip, false, 3, 4);
    }

    // ---- the move

    @Test
    void theBookingMovesAndItsPriceStays() throws Exception {
        var oldTickets = tickets(priya, booking);
        as(owner, get(plan(nilaTrip))).andExpect(status().isOk()).andExpect(jsonPath("$.problem").doesNotExist()).andExpect(jsonPath("$.passengers").value(2))
                .andExpect(jsonPath("$.earnsIfRuns").value(8640)).andExpect(jsonPath(target(janaTrip, "firstCompanyGets")).value(0))
                .andExpect(jsonPath(target(janaTrip, "money.receives")).doesNotExist());

        move(owner, nilaTrip, janaTrip).andExpect(status().isOk()).andExpect(jsonPath("$.moved", hasSize(1))).andExpect(jsonPath("$.moved[0].answer").value("WAITING"))
                .andExpect(jsonPath("$.moved[0].people").value(2))
                .andExpect(jsonPath("$.moved[0].company").value("Nila Travels")).andExpect(jsonPath("$.bookings", hasSize(0)));

        as(priya, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.tripId").value(janaTrip))
                .andExpect(jsonPath("$.fare").value(9600)).andExpect(jsonPath("$.seatPrice").value(4800)).andExpect(jsonPath("$.passengers", hasSize(2)))
                .andExpect(jsonPath("$.passengers[0].seatNo").value(1)).andExpect(jsonPath("$.move.answer").value("WAITING"))
                .andExpect(jsonPath("$.move.fromSeats", hasSize(2))).andExpect(jsonPath("$.move.refund").value(9600)).andExpect(jsonPath("$.move.mayRefuse").value(true));
        assertThat(booked(janaTrip)).isEqualTo(2);
        assertThat(tripStatus(nilaTrip)).as("nobody is left, so the van is free").isEqualTo("CANCELLED");
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(nilaTrip).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT original_trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single()).isEqualTo(nilaTrip);
        assertThat(tickets(priya, booking)).hasSize(2).doesNotContainAnyElementsOf(oldTickets);
        assertThat(jdbc.sql("SELECT count(*) FROM tickets WHERE booking_id = ?::uuid AND status = 'CANCELLED'").param(booking).query(Integer.class).single()).isEqualTo(2);
        assertThat(SENT.get(priya.phone())).contains("Your van has changed", "Colombo - Jaffna", "You pay nothing extra");
        as(jana, get("/api/v1/trips/" + janaTrip + "/passengers")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].fare").doesNotExist())
                .andExpect(jsonPath("$[0].companyGets").value(4000.0)).andExpect(jsonPath("$[0].moved").value("WAITING"));
    }

    @Test
    void theReceivingCompanyEarnsItsOwnPriceButNeverMoreThanIsLeft() throws Exception {
        var dear = trip(person("PASSENGER"), evening.plusSeconds(3600), 5000, true, "Colombo", "Jaffna");
        var url = "/api/v1/admin/trips/" + nilaTrip + "/transfers";
        as(admin, get(url)).andExpect(jsonPath(target(janaTrip, "money.customersPaid")).value(9600.0)).andExpect(jsonPath(target(janaTrip, "money.commission")).value(960.0))
                .andExpect(jsonPath(target(janaTrip, "money.receives")).value(8000.0)).andExpect(jsonPath(target(janaTrip, "money.difference")).value(640.0))
                .andExpect(jsonPath(target(janaTrip, "money.differenceToPlatform")).value(640.0))
                .andExpect(jsonPath(target(dear, "money.receives")).value(8640.0)).andExpect(jsonPath(target(dear, "money.difference")).value(0.0));
        as(admin, post(url).content(to(dear))).andExpect(status().isOk()).andExpect(jsonPath("$.moved[0].money.receives").value(8640.0));
        assertThat(jdbc.sql("SELECT requested_as FROM trip_transfers WHERE from_trip_id = ?::uuid").param(nilaTrip).query(String.class).single()).isEqualTo("ADMIN");
        assertThat(jdbc.sql("SELECT count(*) FROM audit_logs WHERE action = 'TRIP_PASSENGERS_MOVED' AND entity_id = ?::uuid").param(nilaTrip).query(Integer.class).single())
                .isEqualTo(1);
    }

    @Test
    void aMoveWithinOneCompanyKeepsItsEarnings() throws Exception {
        var second = secondTrip(owner, evening.plusSeconds(7200), 3000);
        as(owner, get(plan(nilaTrip))).andExpect(jsonPath(target(second, "firstCompanyGets")).value(8640.0));
        move(owner, nilaTrip, second).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT difference_amount::int FROM booking_transfers WHERE booking_id = ?::uuid").param(booking).query(Integer.class).single()).isZero();
    }

    @Test
    void onlySuitableTripsAreOffered() throws Exception {
        var closed = trip(person("PASSENGER"), evening, 4000, false, "Colombo", "Jaffna");
        var otherWay = trip(person("PASSENGER"), evening, 4000, true, "Jaffna", "Colombo");
        var nextDay = trip(person("PASSENGER"), evening.plusSeconds(86_400), 4000, true, "Colombo", "Jaffna");
        var full = trip(person("PASSENGER"), evening, 4000, true, "Colombo", "Jaffna");
        jdbc.sql("UPDATE trip_seats SET state = 'BLOCKED' WHERE trip_id = ?::uuid AND seat_no > 1").param(full).update();
        var ladies = trip(person("PASSENGER"), evening, 4000, true, "Colombo", "Jaffna");
        jdbc.sql("UPDATE trip_seats SET ladies_designated = true WHERE trip_id = ?::uuid AND seat_no > 1").param(ladies).update();
        List<String> offered = JsonPath.read(as(owner, get(plan(nilaTrip))).andReturn().getResponse().getContentAsString(), "$.targets[?(@.possible == true)].tripId");
        assertThat(offered).contains(janaTrip).doesNotContain(closed, otherWay, nextDay, full, ladies, nilaTrip);
        for (var wrong : List.of(closed, otherWay, nextDay)) {
            move(owner, nilaTrip, wrong).andExpect(jsonPath("$.code").value("TRIP_NOT_POSSIBLE"));
        }
        for (var small : List.of(full, ladies)) {
            move(owner, nilaTrip, small).andExpect(jsonPath("$.code").value("NOT_ENOUGH_SEATS"));
        }
    }

    @Test
    void womenKeepTheSeatsThatAreForThem() throws Exception {
        jdbc.sql("UPDATE trip_seats SET ladies_designated = true WHERE trip_id = ?::uuid AND seat_no = 5").param(janaTrip).update();
        var woman = person("PASSENGER");
        var hers = paid(woman, nilaTrip, true, 7);
        move(owner, nilaTrip, janaTrip).andExpect(status().isOk());
        as(woman, get("/api/v1/bookings/" + hers)).andExpect(jsonPath("$.passengers[0].seatNo").value(5));
    }

    @Test
    void whoIsNotAllowedCannotMoveAnybody() throws Exception {
        as(jana, get(plan(nilaTrip))).andExpect(status().isNotFound());
        move(jana, nilaTrip, janaTrip).andExpect(status().isNotFound());
        assertThat(move(priya, nilaTrip, janaTrip).andReturn().getResponse().getStatus()).isIn(403, 404);
        as(owner, post("/api/v1/admin/trips/" + nilaTrip + "/transfers").content(to(janaTrip))).andExpect(status().isForbidden());
        as(owner, get("/api/v1/admin/transfers")).andExpect(status().isForbidden());
        assertThat(tripStatus(nilaTrip)).isEqualTo("PUBLISHED");
    }

    @Test
    void afterTheDeadlineNobodyIsMoved() throws Exception {
        rule(owner, "TRANSFER_DEADLINE", "{\"hoursBeforeDeparture\": 9000}");
        as(owner, get(plan(nilaTrip))).andExpect(jsonPath("$.problem").value("TOO_LATE")).andExpect(jsonPath("$.targets", hasSize(0)));
        move(owner, nilaTrip, janaTrip).andExpect(jsonPath("$.code").value("TOO_LATE"));
    }

    @Test
    void theAdminSeesTripsWithFewPassengers() throws Exception {
        List<String> found = JsonPath.read(as(admin, get("/api/v1/admin/transfers")).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$[*].tripId");
        assertThat(found).contains(nilaTrip).doesNotContain(janaTrip);
    }

    @Test
    void aTripThatSomebodyIsPayingForStaysOnSale() throws Exception {
        var late = person("PASSENGER");
        var waiting = hold(late, nilaTrip, false, 9);
        move(owner, nilaTrip, janaTrip).andExpect(status().isOk());
        assertThat(tripStatus(nilaTrip)).isEqualTo("PUBLISHED");
        pay(late, waiting);
        as(late, get("/api/v1/bookings/" + waiting)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.tripId").value(nilaTrip));
    }

    @Test
    void movesAndNewBookingsNeverOverfillAVan() throws Exception {
        jdbc.sql("UPDATE trip_seats SET state = 'BLOCKED' WHERE trip_id = ?::uuid AND seat_no > 3").param(janaTrip).update();
        var calls = new ArrayList<Callable<Integer>>();
        calls.add(() -> move(owner, nilaTrip, janaTrip).andReturn().getResponse().getStatus());
        calls.add(() -> as(admin, post("/api/v1/admin/trips/" + nilaTrip + "/transfers").content(to(janaTrip))).andReturn().getResponse().getStatus());
        for (int i = 0; i < 12; i++) {
            var person = person("PASSENGER");
            var seat = 1 + i % 3;
            calls.add(() -> as(person, post("/api/v1/bookings").header("Idempotency-Key", UUID.randomUUID().toString()).content(body(janaTrip, false, seat)))
                    .andReturn().getResponse().getStatus());
        }
        assertThat(together(calls)).allMatch(answer -> answer == 200 || answer == 201 || answer == 409);
        var moved = tripStatus(nilaTrip).equals("CANCELLED");
        assertThat(booked(janaTrip)).isEqualTo(moved ? 2 : 0);
        assertThat(booked(nilaTrip)).isEqualTo(moved ? 0 : 2);
        as(priya, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.passengers", hasSize(2))).andExpect(jsonPath("$.tripId").value(moved ? janaTrip : nilaTrip));
    }

    // ---- the answer

    @Test
    void thePassengerAcceptsOnce() throws Exception {
        move(owner, nilaTrip, janaTrip);
        answer(person("PASSENGER"), "accept").andExpect(status().isNotFound());
        answer(priya, "accept").andExpect(status().isOk()).andExpect(jsonPath("$.move.answer").value("ACCEPTED"));
        answer(priya, "refuse").andExpect(jsonPath("$.code").value("ANSWER_NOT_POSSIBLE"));
        as(owner, get(plan(nilaTrip))).andExpect(jsonPath("$.moved[0].answer").value("ACCEPTED"));
    }

    @Test
    void whoRefusesGetsTheMoneyMarkedForReturn() throws Exception {
        move(owner, nilaTrip, janaTrip);
        answer(priya, "refuse").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.move.answer").value("REFUSED"))
                .andExpect(jsonPath("$.move.refund").value(9600.0)).andExpect(jsonPath("$.fare").value(9600)).andExpect(jsonPath("$.seatPrice").value(4800.0));
        assertThat(booked(janaTrip)).isZero();
        assertThat(tickets(priya, booking)).isEmpty();
        assertThat(jdbc.sql("SELECT status FROM payments WHERE booking_id = ?::uuid").param(booking).query(String.class).single()).isEqualTo("REFUND_PENDING");
        as(admin, get("/api/v1/admin/trips/" + nilaTrip + "/transfers")).andExpect(jsonPath("$.moved[0].answer").value("REFUSED"))
                .andExpect(jsonPath("$.moved[0].seats").value("")).andExpect(jsonPath("$.moved[0].money").doesNotExist());
        answer(priya, "refuse").andExpect(jsonPath("$.code").value("ANSWER_NOT_POSSIBLE"));
        as(priya, get("/api/v1/bookings")).andExpect(status().isOk());
    }

    @Test
    void anotherTripCostsNothingExtra() throws Exception {
        var dear = trip(person("PASSENGER"), evening.plusSeconds(3600), 6000, true, "Colombo", "Jaffna");
        move(owner, nilaTrip, janaTrip);
        as(priya, get("/api/v1/bookings/" + booking + "/move/trips")).andExpect(status().isOk()).andExpect(jsonPath("$[?(@.tripId == '" + dear + "')]", hasSize(1)));
        as(priya, post("/api/v1/bookings/" + booking + "/move/other-trip").content("{\"tripId\": \"%s\"}".formatted(dear))).andExpect(status().isOk())
                .andExpect(jsonPath("$.tripId").value(dear)).andExpect(jsonPath("$.fare").value(9600)).andExpect(jsonPath("$.move.answer").value("OTHER_TRIP"));
        assertThat(booked(janaTrip)).isZero();
        assertThat(booked(dear)).isEqualTo(2);
        assertThat(tripStatus(janaTrip)).as("the trip of Jana Travels goes on").isEqualTo("PUBLISHED");
        assertThat(jdbc.sql("SELECT provider_amount::int FROM booking_transfers WHERE booking_id = ?::uuid ORDER BY created_at DESC LIMIT 1").param(booking)
                .query(Integer.class).single()).isEqualTo(8640);
        as(admin, get("/api/v1/admin/trips/" + nilaTrip + "/transfers")).andExpect(jsonPath("$.moved[0].money.receives").value(8640.0))
                .andExpect(jsonPath("$.moved[0].money.difference").value(0.0));
    }

    @Test
    void theTermsOfTheMoveCountAndNotLaterOnes() throws Exception {
        rule(owner, "TRANSFER_REFUSAL", TERMS.formatted(false, 60, false, 1, "ACCEPT"));
        move(owner, nilaTrip, janaTrip);
        rule(jana, "TRANSFER_REFUSAL", TERMS.formatted(true, 100, true, 1, "ACCEPT"));
        as(priya, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.move.mayRefuse").value(false)).andExpect(jsonPath("$.move.mayChooseOther").value(false));
        answer(priya, "refuse").andExpect(jsonPath("$.code").value("ANSWER_NOT_POSSIBLE"));
        as(priya, get("/api/v1/bookings/" + booking + "/move/trips")).andExpect(jsonPath("$", hasSize(0)));
        answer(priya, "accept").andExpect(status().isOk());
    }

    @Test
    void silenceMeansTravellingOrARefund() throws Exception {
        rule(owner, "TRANSFER_REFUSAL", TERMS.formatted(true, 50, true, 9000, "ACCEPT"));
        move(owner, nilaTrip, janaTrip);
        answer(priya, "refuse").andExpect(jsonPath("$.code").value("ANSWER_NOT_POSSIBLE"));
        endWithoutAnswer();
        as(priya, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.move.answer").value("NONE"));

        var other = person("PASSENGER");
        var third = secondTrip(jana, evening.plusSeconds(5400), 4000);
        var second = paid(other, third, false, 1);
        rule(jana, "TRANSFER_REFUSAL", TERMS.formatted(true, 50, true, 9000, "REFUND"));
        move(jana, third, janaTrip).andExpect(status().isOk());
        endWithoutAnswer();
        as(other, get("/api/v1/bookings/" + second)).andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.move.refund").value(2000.0));
        endWithoutAnswer();
    }

    @Test
    void aBookingCanBeMovedAgain() throws Exception {
        var last = trip(person("PASSENGER"), evening.plusSeconds(3600), 4400, true, "Colombo", "Jaffna");
        move(owner, nilaTrip, janaTrip);
        move(jana, janaTrip, last).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT provider_amount::int FROM booking_transfers WHERE booking_id = ?::uuid ORDER BY created_at DESC LIMIT 1").param(booking)
                .query(Integer.class).single()).as("still one commission").isEqualTo(8640);
        as(priya, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.tripId").value(last)).andExpect(jsonPath("$.move.answer").value("WAITING"));
        as(owner, get(plan(nilaTrip))).andExpect(jsonPath("$.moved[0].answer").value("NONE"));
        answer(priya, "accept").andExpect(status().isOk());
    }

    // ---- steps

    private static final String TERMS = "{\"allowed\": %s, \"refundPercent\": %d, \"offerOtherTrip\": %s, \"answerUntilHours\": %d, \"withoutAnswer\": \"%s\"}";

    private void rule(Person company, String key, String value) {
        jdbc.sql("INSERT INTO business_rules (rule_key, owner_id, value, effective) VALUES (?, ?::uuid, ?::jsonb, tstzrange(now(), NULL))")
                .params(key, companyId(company), value).update();
    }

    private void endWithoutAnswer() {
        schedule.getScheduledTasks().stream().filter(task -> task.toString().endsWith("Transfers.endWithoutAnswer")).findFirst().orElseThrow().getTask().getRunnable().run();
    }

    private static String plan(String trip) {
        return "/api/v1/trips/" + trip + "/transfers";
    }

    private static String to(String trip) {
        return "{\"toTripId\": \"%s\"}".formatted(trip);
    }

    private static String target(String trip, String field) {
        return "$.targets[?(@.tripId == '" + trip + "')]." + field;
    }

    private ResultActions move(Person person, String from, String to) throws Exception {
        return as(person, post(plan(from)).content(to(to)));
    }

    private ResultActions answer(Person person, String answer) throws Exception {
        return as(person, post("/api/v1/bookings/" + booking + "/move/" + answer));
    }

    private String trip(Person company, Instant departs, int price, boolean open, String from, String to) throws Exception {
        approvedCompany(company);
        return onSale(company, departs, price, open, from, to);
    }

    private String secondTrip(Person company, Instant departs, int price) throws Exception {
        return onSale(company, departs, price, true, "Colombo", "Jaffna");
    }

    private String onSale(Person company, Instant departs, int price, boolean open, String from, String to) throws Exception {
        var van = approvedVehicle(company);
        var driver = approvedDriver(company, person("PASSENGER"));
        var id = read(as(company, post("/api/v1/trips").content("""
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": [], "vehicleId": "%s", "mode": "FLEXIBLE",
                 "seatPrice": %d, "wholeVehiclePrice": 65000, "acceptsTransfers": %s}"""
                .formatted(place(from), place(to), departs, departs.plusSeconds(8 * 3600), van, price, open))).andExpect(status().isCreated()), "$.id");
        as(company, post("/api/v1/trips/" + id + "/publish").content("{\"driverId\": \"%s\"}".formatted(driver))).andExpect(status().isOk());
        return id;
    }

    private String body(String trip, boolean woman, Integer... seats) {
        var people = List.of(seats).stream().map(seat -> "{\"seatNo\": %d, \"fullName\": \"Test Passenger\", \"phone\": \"+94775550142\", \"woman\": %s}".formatted(seat, woman))
                .collect(Collectors.joining(","));
        return "{\"tripId\": \"%s\", \"pickupStopId\": \"%s\", \"dropoffStopId\": \"%s\", \"passengers\": [%s]}".formatted(trip, stop(trip, true), stop(trip, false), people);
    }

    private String hold(Person person, String trip, boolean woman, Integer... seats) throws Exception {
        return read(as(person, post("/api/v1/bookings").header("Idempotency-Key", UUID.randomUUID().toString()).content(body(trip, woman, seats))).andExpect(status().isCreated()), "$.id");
    }

    private String paid(Person person, String trip, boolean woman, Integer... seats) throws Exception {
        var id = hold(person, trip, woman, seats);
        pay(person, id);
        return id;
    }

    private void pay(Person person, String id) throws Exception {
        var payment = read(as(person, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"transferNotice\": \"2026-12\"}".formatted(id))), "$.id");
        as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("SUCCESS"));
    }

    private List<String> tickets(Person person, String id) throws Exception {
        return JsonPath.read(as(person, get("/api/v1/bookings/" + id + "/tickets")).andReturn().getResponse().getContentAsString(), "$[*].qr");
    }

    private int booked(String trip) {
        return jdbc.sql("SELECT count(*) FROM trip_seats WHERE trip_id = ?::uuid AND state = 'BOOKED'").param(trip).query(Integer.class).single();
    }

    private String tripStatus(String trip) {
        return jdbc.sql("SELECT status FROM trips WHERE id = ?::uuid").param(trip).query(String.class).single();
    }

    private String stop(String trip, boolean pickup) {
        return jdbc.sql("SELECT id::text FROM trip_stops WHERE trip_id = ?::uuid AND allows_pickup = ?").params(trip, pickup).query(String.class).single();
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
