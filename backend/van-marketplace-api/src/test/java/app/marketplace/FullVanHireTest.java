package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.bookings.Bookings;
import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.stream.IntStream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.ResultActions;

/** The whole van, at a fixed price or after asking, and what happens to the seat trip of the same van (rules H1 to H4). */
class FullVanHireTest extends CompanySteps {

    private static final Instant MORNING = TODAY.plusDays(12).atTime(LocalTime.of(9, 0)).atZone(ZoneId.of("Asia/Colombo")).toInstant();
    private static final String CONTACT = "{\"fullName\": \"Test Passenger\", \"phone\": \"+94775550142\"}";

    @Autowired
    Bookings bookings;

    private String van;
    private String driver;
    private Person driverPerson;
    private Person passenger;

    @BeforeEach
    void aCompany() throws Exception {
        approvedCompany(owner);
        van = approvedVehicle(owner);
        driverPerson = person("PASSENGER");
        driver = approvedDriver(owner, driverPerson);
        passenger = person("PASSENGER");
    }

    // ---- a fixed price

    @Test
    void theWholeVanIsBookedAtItsFixedPrice() throws Exception {
        var trip = seatTrip("FLEXIBLE");
        var id = read(bookVan(passenger, trip, 8).andExpect(status().isCreated()).andExpect(jsonPath("$.type").value("WHOLE_VEHICLE"))
                .andExpect(jsonPath("$.fare").value(65000)).andExpect(jsonPath("$.passengerCount").value(8)), "$.id");
        bookSeat(person("PASSENGER"), trip).andExpect(jsonPath("$.code").value("SEAT_TAKEN"));
        bookVan(person("PASSENGER"), trip, 2).andExpect(jsonPath("$.code").value("VAN_NOT_FREE"));

        paid(passenger, id).andExpect(jsonPath("$.status").value("SUCCESS"));
        as(passenger, get("/api/v1/bookings/" + id)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.registrationNumber").exists());
        as(passenger, get("/api/v1/bookings/" + id + "/tickets")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].seatNo").doesNotExist());
        release("VAN", trip).andExpect(status().isOk());
        as(owner, get("/api/v1/trips/" + trip + "/passengers")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].people").value(8))
                .andExpect(jsonPath("$[0].fare").value(65000));
        assertThat(jdbc.sql("SELECT locked_mode FROM trips WHERE id = ?::uuid").param(trip).query(String.class).single()).isEqualTo("PRIVATE_ONLY");
        assertThat(SENT.get(passenger.phone())).contains("the full van");
    }

    @Test
    void aSoldSeatEndsTheOfferOfTheWholeVan() throws Exception {
        var trip = seatTrip("FLEXIBLE");
        var id = read(bookSeat(passenger, trip).andExpect(status().isCreated()), "$.id");
        bookVan(person("PASSENGER"), trip, 2).andExpect(jsonPath("$.code").value("VAN_NOT_FREE"));
        as(passenger, post("/api/v1/bookings/" + id + "/cancel")).andExpect(status().isOk());
        bookVan(person("PASSENGER"), trip, 15).andExpect(jsonPath("$.code").value("TOO_MANY_PASSENGERS"));
        bookVan(person("PASSENGER"), trip, 14).andExpect(status().isCreated());
    }

    @Test
    void seatsAndTheWholeVanAreNeverSoldTogether() throws Exception {
        var trip = seatTrip("FLEXIBLE");
        var calls = new ArrayList<Callable<Integer>>();
        for (int i = 0; i < 30; i++) {
            var who = person("PASSENGER");
            var whole = i % 2 == 0;
            calls.add(() -> (whole ? bookVan(who, trip, 4) : bookSeat(who, trip)).andReturn().getResponse().getStatus());
        }
        assertThat(together(calls)).allMatch(answer -> answer == 201 || answer == 409).contains(201);
        var types = jdbc.sql("SELECT DISTINCT booking_type FROM bookings WHERE trip_id = ?::uuid").param(trip).query(String.class).list();
        assertThat(types).hasSize(1);
        assertThat(jdbc.sql("SELECT count(*) FROM bookings WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single()).isEqualTo(1);
    }

    // ---- asking for a price

    @Test
    void fromAskingToTheTicket() throws Exception {
        var request = ask(passenger);
        as(owner, get("/api/v1/private-hires/leads")).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(request), hasSize(1)));
        as(owner, get("/api/v1/private-hires/leads/" + request + "/vans")).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].givesWay", hasSize(0)))
                .andExpect(jsonPath("$[0].drivers[0].id").value(driver));
        var quote = quoted(request);
        sendQuote(request).andExpect(jsonPath("$.code").value("ALREADY_ANSWERED"));
        as(passenger, get("/api/v1/private-hires/requests/" + request)).andExpect(jsonPath("$.quotes", hasSize(1))).andExpect(jsonPath("$.quotes[0].price").value(52000))
                .andExpect(jsonPath("$.quotes[0].company").value("Nila Travels"));

        var booking = accepted(passenger, quote);
        assertThat(accepted(passenger, quote)).as("asking twice").isEqualTo(booking);
        as(passenger, post("/api/v1/private-hires/requests/" + request + "/cancel")).andExpect(jsonPath("$.code").value("REQUEST_BEING_PAID"));
        as(owner, post("/api/v1/private-hires/quotes/" + quote + "/withdraw")).andExpect(jsonPath("$.code").value("QUOTE_TAKEN"));
        paid(passenger, booking).andExpect(jsonPath("$.status").value("SUCCESS"));

        as(passenger, get("/api/v1/private-hires/requests/" + request)).andExpect(jsonPath("$.status").value("ACCEPTED"))
                .andExpect(jsonPath("$.quotes[0].bookingId").value(booking));
        as(passenger, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.status").value("CONFIRMED")).andExpect(jsonPath("$.product").value("PRIVATE_HIRE"))
                .andExpect(jsonPath("$.fare").value(52000)).andExpect(jsonPath("$.driver").value("R. Nathan"));
        assertThat(SENT.get(driverPerson.phone())).contains("New trip for you");
        // The van is taken now.
        var other = ask(person("PASSENGER"));
        as(owner, get("/api/v1/private-hires/leads/" + other + "/vans")).andExpect(jsonPath("$", hasSize(0)));
        sendQuote(other).andExpect(jsonPath("$.code").value("VEHICLE_BUSY"));
    }

    @Test
    void theSeatTripPausesWhileTheHireIsPaidAndThenEnds() throws Exception {
        var trip = seatTrip("SEAT_ONLY");
        var request = ask(passenger);
        as(owner, get("/api/v1/private-hires/leads/" + request + "/vans")).andExpect(jsonPath("$[0].givesWay", hasSize(1)));
        var quote = quoted(request);
        assertThat(state(trip)).as("a price alone changes nothing").isEqualTo("PUBLISHED");

        var booking = accepted(passenger, quote);
        assertThat(state(trip)).isEqualTo("PAUSED");
        bookSeat(person("PASSENGER"), trip).andExpect(status().isNotFound());
        paid(passenger, booking);
        assertThat(state(trip)).isEqualTo("WITHDRAWN");
        assertThat(jdbc.sql("SELECT status FROM trip_assignments WHERE trip_id = ?::uuid").param(trip).query(String.class).single()).isEqualTo("RELEASED");
    }

    @Test
    void theSeatTripGoesBackOnSaleWhenNobodyPays() throws Exception {
        var trip = seatTrip("SEAT_ONLY");
        var request = ask(passenger);
        var quote = quoted(request);
        var first = accepted(passenger, quote);
        as(passenger, post("/api/v1/bookings/" + first + "/cancel")).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(state(trip)).isEqualTo("PUBLISHED");

        // The price still stands, so the passenger can try again. This time the time runs out.
        var second = accepted(passenger, quote);
        assertThat(second).isNotEqualTo(first);
        var payment = read(as(passenger, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\"}".formatted(second))).andExpect(status().isOk()), "$.id");
        assertThat(state(trip)).isEqualTo("PAUSED");
        jdbc.sql("UPDATE seat_holds SET expires_at = now() - interval '1 second' WHERE booking_id = ?::uuid").param(second).update();
        bookings.expire();
        assertThat(state(trip)).isEqualTo("PUBLISHED");
        bookSeat(person("PASSENGER"), trip).andExpect(status().isCreated());

        // Now somebody has a seat: the money that comes too late goes back, and the van cannot be hired any more.
        as(passenger, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        accept(passenger, quote).andExpect(jsonPath("$.code").value("QUOTE_GONE"));
        assertThat(state(trip)).isEqualTo("PUBLISHED");
        as(owner, get("/api/v1/private-hires/leads/" + request + "/vans")).andExpect(jsonPath("$", hasSize(0)));
    }

    @Test
    void aPaidHireCanBeCancelledByThePassenger() throws Exception {
        var trip = seatTrip("SEAT_ONLY");
        var request = ask(passenger);
        var booking = accepted(passenger, quoted(request));
        paid(passenger, booking);
        as(passenger, post("/api/v1/bookings/" + booking + "/cancel").content("{\"refund\": 52000}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(state(hireTrip(booking))).isEqualTo("WITHDRAWN");
        assertThat(state(trip)).as("it had ended for good").isEqualTo("WITHDRAWN");
        assertThat(SENT.get(driverPerson.phone())).contains("no longer yours");
        as(passenger, get("/api/v1/private-hires/requests/" + request)).andExpect(jsonPath("$.status").value("CANCELLED"));
        quoted(ask(passenger));
    }

    @Test
    void aPaidHireCanBeCancelledByTheCompany() throws Exception {
        var booking = accepted(passenger, quoted(ask(passenger)));
        var hire = hireTrip(booking);
        var cancel = post("/api/v1/trips/" + hire + "/cancel").content("{\"reason\": \"Engine\", \"refundPassengers\": true}");
        as(owner, cancel).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        paid(passenger, booking);
        as(owner, cancel).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        as(passenger, get("/api/v1/bookings/" + booking + "/refunds")).andExpect(jsonPath("$[0].amount").value(52000.0));
    }

    private String hireTrip(String booking) {
        return jdbc.sql("SELECT trip_id::text FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }

    @Test
    void aSeatAndAHireAtTheSameMoment() throws Exception {
        for (int round = 0; round < 5; round++) {
            var trip = seatTrip("SEAT_ONLY");
            var quote = quoted(ask(passenger));
            var other = person("PASSENGER");
            var answers = together(List.<Callable<Integer>>of(
                    () -> accept(passenger, quote).andReturn().getResponse().getStatus(),
                    () -> bookSeat(other, trip).andReturn().getResponse().getStatus()));

            assertThat(answers).as("round " + round).filteredOn(answer -> answer < 300).hasSize(1);
            // Free the van for the next round.
            jdbc.sql("UPDATE seat_holds SET expires_at = now() - interval '1 second' WHERE trip_id IN (SELECT id FROM trips WHERE owner_id = ?::uuid)")
                    .param(companyId(owner)).update();
            bookings.expire();
            jdbc.sql("UPDATE trip_assignments SET status = 'RELEASED' WHERE trip_id = ?::uuid").param(trip).update();
            jdbc.sql("UPDATE trips SET status = 'CANCELLED' WHERE id = ?::uuid").param(trip).update();
            jdbc.sql("UPDATE private_hire_requests SET status = 'CANCELLED' WHERE passenger_id = ?").param(passenger.id()).update();
        }
    }

    @Test
    void twoGroupsWantTheSameVan() throws Exception {
        var people = IntStream.range(0, 10).mapToObj(i -> person("PASSENGER")).toList();
        var quotes = new ArrayList<String>();
        for (var one : people) {
            quotes.add(quoted(ask(one)));
        }
        var answers = together(IntStream.range(0, 10).<Callable<Integer>>mapToObj(i -> () -> accept(people.get(i), quotes.get(i)).andReturn().getResponse().getStatus()).toList());
        assertThat(answers).filteredOn(answer -> answer == 200).hasSize(1);
        assertThat(answers).filteredOn(answer -> answer == 409).hasSize(9);
    }

    @Test
    void whatIsRefused() throws Exception {
        var request = ask(passenger);
        send(passenger, body(MORNING).replace("\"passengers\": 8", "\"passengers\": 0")).andExpect(status().isBadRequest());
        send(passenger, body(Instant.now().plusSeconds(3600))).andExpect(jsonPath("$.code").value("TIMES_WRONG"));
        send(passenger, body(MORNING).replace("\"note\"", "\"categoryId\": \"%s\", \"note\"".formatted(UUID.randomUUID()))).andExpect(jsonPath("$.code").value("CATEGORY_UNKNOWN"));
        mvc.perform(get("/api/v1/private-hires/requests")).andExpect(status().isUnauthorized());

        var quote = quoted(request);
        var stranger = person("PASSENGER");
        as(stranger, get("/api/v1/private-hires/requests/" + request)).andExpect(status().isNotFound());
        accept(stranger, quote).andExpect(status().isNotFound());
        assertThat(as(stranger, get("/api/v1/private-hires/leads")).andReturn().getResponse().getStatus()).isIn(403, 404);
        assertThat(as(stranger, post("/api/v1/private-hires/quotes/" + quote + "/withdraw")).andReturn().getResponse().getStatus()).isIn(403, 404);

        as(owner, post("/api/v1/private-hires/quotes/" + quote + "/withdraw")).andExpect(jsonPath("$.quotes[0].status").value("WITHDRAWN"));
        as(passenger, get("/api/v1/private-hires/requests/" + request)).andExpect(jsonPath("$.quotes", hasSize(0)));
        accept(passenger, quote).andExpect(jsonPath("$.code").value("QUOTE_GONE"));
        assertThat(quoted(request)).isNotEqualTo(quote);
        as(passenger, post("/api/v1/private-hires/requests/" + request + "/cancel")).andExpect(jsonPath("$.status").value("CANCELLED"))
                .andExpect(jsonPath("$.quotes[0].status").value("DECLINED"));
        sendQuote(request).andExpect(jsonPath("$.code").value("REQUEST_ENDED"));
    }

    @Test
    void aCompanySeesOnlyWhatItCanDriveAndWants() throws Exception {
        var request = ask(passenger);
        var big = read(send(passenger, body(MORNING).replace("\"passengers\": 8", "\"passengers\": 40")), "$.id");
        var own = ask(owner);
        assertThat(told(owner, "COMPANY")).as("only the request that fits").filteredOn("HIRE_REQUEST"::equals).hasSize(1);
        as(owner, get("/api/v1/private-hires/leads")).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(request), hasSize(1)))
                .andExpect(jsonPath("$[?(@.id == '%s')]".formatted(big), hasSize(0))).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(own), hasSize(0)));
        as(owner, post("/api/v1/private-hires/leads/" + request + "/dismiss")).andExpect(status().isNoContent());
        as(owner, get("/api/v1/private-hires/leads")).andExpect(jsonPath("$[?(@.id == '%s')]".formatted(request), hasSize(0)));
        assertThat(told(passenger, "PASSENGER")).isEmpty();
        var quote = quoted(request);
        as(owner, post("/api/v1/private-hires/quotes/" + quote + "/withdraw")).andExpect(status().isOk());
        assertThat(told(passenger, "PASSENGER")).containsExactly("HIRE_PRICE");
        assertThat(SENT.get(passenger.phone())).contains("offers LKR", "Colombo");
    }

    // ---- extra charges

    @Test
    void nobodyAsksForMoreThanTheAdminAllows() throws Exception {
        var trip = seatTrip("PRIVATE_ONLY");
        paid(passenger, read(bookVan(passenger, trip, 8), "$.id"));
        var settings = "/api/v1/trips/" + trip + "/additional-charges/settings";
        for (var one : List.of(owner, driverPerson)) {
            as(one, get(settings)).andExpect(jsonPath("$.enabled").value(false)).andExpect(jsonPath("$.kinds", hasSize(0)));
        }
        as(passenger, get(settings)).andExpect(status().isNotFound());
        extra(owner, trip, 100).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("EXTRA_CHARGES_OFF"));
        jdbc.sql("UPDATE trips SET status = 'IN_PROGRESS', actual_started_at = now() WHERE id = ?::uuid").param(trip).update();
        as(driverPerson, post("/api/v1/driver/trips/" + trip + "/additional-charges").content("{\"type\": \"WAITING\", \"note\": \"Waited\", \"amount\": 100}"))
                .andExpect(jsonPath("$.code").value("EXTRA_CHARGES_OFF"));

        allowExtras();
        as(owner, get(settings)).andExpect(jsonPath("$.enabled").value(true)).andExpect(jsonPath("$.kinds", hasSize(2)))
                .andExpect(jsonPath("$.kinds[1].type").value("EXTRA_STOP")).andExpect(jsonPath("$.kinds[1].maximum").value(1500));
        extra(owner, trip, 1501).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CHARGE_TOO_HIGH"));
        as(owner, post("/api/v1/additional-charges").content("{\"tripId\": \"%s\", \"type\": \"TOLL\", \"note\": \"Toll\", \"amount\": 100}".formatted(trip)))
                .andExpect(jsonPath("$.code").value("CHARGE_KIND_OFF"));
        extra(owner, trip, 1500).andExpect(status().isCreated());
    }

    @Test
    void anExtraChargeIsPaidOnlyAfterTheApproval() throws Exception {
        allowExtras();
        var trip = seatTrip("PRIVATE_ONLY");
        extra(owner, trip, 1500).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NO_HIRE"));
        var booking = read(bookVan(passenger, trip, 8), "$.id");
        extra(owner, trip, 1500).andExpect(jsonPath("$.code").value("NO_HIRE"));
        paid(passenger, booking);

        var charge = read(extra(owner, trip, 1500).andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("PENDING_APPROVAL")), "$.id");
        assertThat(SENT.get(passenger.phone())).contains("LKR 1,500 extra");
        assertThat(told(passenger, "PASSENGER")).containsExactly("VAN_BOOKED", "CHARGE_ASKED");
        payExtra(passenger, booking, charge).andExpect(jsonPath("$.code").value("CHARGE_NOT_PAYABLE"));
        // Only the passenger decides. The company and the driver cannot.
        for (var other : List.of(owner, driverPerson, person("PASSENGER"))) {
            as(other, post("/api/v1/additional-charges/" + charge + "/approve")).andExpect(status().isNotFound());
            as(other, get("/api/v1/bookings/" + booking + "/additional-charges")).andExpect(status().isNotFound());
        }
        as(passenger, post("/api/v1/additional-charges/" + charge + "/approve")).andExpect(jsonPath("$.status").value("APPROVED"));
        as(passenger, post("/api/v1/additional-charges/" + charge + "/reject")).andExpect(jsonPath("$.code").value("CHARGE_DECIDED"));
        assertThat(told(owner, "COMPANY")).endsWith("VAN_HIRED", "CHARGE_APPROVED");
        payExtra(person("PASSENGER"), booking, charge).andExpect(status().isNotFound());

        var payment = read(payExtra(passenger, booking, charge).andExpect(status().isOk()).andExpect(jsonPath("$.amount").value(1500))
                .andExpect(jsonPath("$.chargeId").value(charge)), "$.id");
        assertThat(JsonPath.<String>read(payExtra(passenger, booking, charge).andReturn().getResponse().getContentAsString(), "$.id")).as("asking twice").isEqualTo(payment);
        as(passenger, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("SUCCESS"));
        as(passenger, get("/api/v1/bookings/" + booking + "/additional-charges")).andExpect(jsonPath("$[0].status").value("PAID"));
        payExtra(passenger, booking, charge).andExpect(jsonPath("$.code").value("CHARGE_NOT_PAYABLE"));
        as(owner, post("/api/v1/additional-charges/" + charge + "/withdraw")).andExpect(jsonPath("$.code").value("CHARGE_DECIDED"));
        // The confirmed fare is as before.
        as(passenger, get("/api/v1/bookings/" + booking)).andExpect(jsonPath("$.fare").value(65000)).andExpect(jsonPath("$.status").value("CONFIRMED"));
    }

    @Test
    void anExtraChargeIsRefusedOrTakenBack() throws Exception {
        allowExtras();
        var trip = seatTrip("PRIVATE_ONLY");
        var booking = read(bookVan(passenger, trip, 8), "$.id");
        paid(passenger, booking);
        extra(owner, trip, 0).andExpect(status().isBadRequest());

        var refused = read(extra(owner, trip, 900), "$.id");
        as(passenger, post("/api/v1/additional-charges/" + refused + "/reject")).andExpect(jsonPath("$.status").value("REJECTED"));
        payExtra(passenger, booking, refused).andExpect(jsonPath("$.code").value("CHARGE_NOT_PAYABLE"));

        // The money for a charge that was taken back goes back too.
        var charge = read(extra(owner, trip, 800), "$.id");
        as(passenger, post("/api/v1/additional-charges/" + charge + "/approve"));
        var payment = read(payExtra(passenger, booking, charge), "$.id");
        assertThat(as(person("PASSENGER"), post("/api/v1/additional-charges/" + charge + "/withdraw")).andReturn().getResponse().getStatus()).isIn(403, 404);
        as(owner, post("/api/v1/additional-charges/" + charge + "/withdraw")).andExpect(jsonPath("$.status").value("WITHDRAWN"));
        as(passenger, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}")).andExpect(jsonPath("$.status").value("REFUND_PENDING"));
        as(passenger, get("/api/v1/bookings/" + booking + "/additional-charges")).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[0].status").value("WITHDRAWN"));
        as(owner, get("/api/v1/trips/" + trip + "/additional-charges")).andExpect(jsonPath("$", hasSize(2)));

        for (int i = 0; i < 5; i++) {
            extra(owner, trip, 100).andExpect(status().isCreated());
        }
        extra(owner, trip, 100).andExpect(jsonPath("$.code").value("TOO_MANY_CHARGES_OPEN"));

        // Another company sees nothing.
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        as(stranger, get("/api/v1/trips/" + trip + "/additional-charges")).andExpect(jsonPath("$", hasSize(0)));
        extra(stranger, trip, 100).andExpect(jsonPath("$.code").value("NO_HIRE"));
    }

    @Test
    void theDriverAsksForAnExtraChargeOnTheRoad() throws Exception {
        allowExtras();
        var trip = seatTrip("PRIVATE_ONLY");
        var booking = read(bookVan(passenger, trip, 8), "$.id");
        paid(passenger, booking);
        var path = "/api/v1/driver/trips/" + trip + "/additional-charges";
        var input = "{\"type\": \"WAITING\", \"note\": \"Waited 1 hour\", \"amount\": 1500}";
        as(driverPerson, post(path).content(input)).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        jdbc.sql("UPDATE trips SET status = 'IN_PROGRESS', actual_started_at = now() WHERE id = ?::uuid").param(trip).update();
        as(passenger, post(path).content(input)).andExpect(jsonPath("$.code").value("TRIP_NOT_FOUND"));
        as(owner, get(path)).andExpect(jsonPath("$.code").value("TRIP_NOT_FOUND"));

        var charge = read(as(driverPerson, post(path).content(input)).andExpect(status().isCreated()), "$.id");
        assertThat(told(passenger, "PASSENGER")).endsWith("CHARGE_ASKED");
        as(owner, get("/api/v1/trips/" + trip + "/additional-charges")).andExpect(jsonPath("$[0].id").value(charge));
        as(passenger, post("/api/v1/additional-charges/" + charge + "/approve")).andExpect(jsonPath("$.status").value("APPROVED"));
        as(driverPerson, get(path)).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].status").value("APPROVED"));
        assertThat(told(driverPerson, "DRIVER")).endsWith("CHARGE_APPROVED");
        assertThat(told(owner, "COMPANY")).endsWith("CHARGE_APPROVED");
    }

    // ---- steps

    private void allowExtras() {
        jdbc.sql("INSERT INTO business_rules (rule_key, owner_id, value, effective) VALUES ('EXTRA_CHARGES', ?::uuid, ?::jsonb, tstzrange(now(), NULL))")
                .params(companyId(owner), "{\"enabled\": true, \"limits\": {\"WAITING\": 1500, \"EXTRA_STOP\": 1500}}").update();
    }

    private ResultActions extra(Person person, String trip, int amount) throws Exception {
        return as(person, post("/api/v1/additional-charges").content("""
                {"tripId": "%s", "type": "EXTRA_STOP", "note": "One more stop, at Anuradhapura", "amount": %d}""".formatted(trip, amount)));
    }

    private ResultActions payExtra(Person person, String booking, String charge) throws Exception {
        return as(person, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\", \"chargeId\": \"%s\"}".formatted(booking, charge)));
    }

    private String seatTrip(String mode) throws Exception {
        var body = """
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": [], "vehicleId": "%s", "mode": "%s",
                 "seatPrice": 4800, "wholeVehiclePrice": 65000, "acceptsTransfers": true}""".formatted(place("Colombo"), place("Jaffna"), MORNING, MORNING.plusSeconds(8 * 3600), van, mode);
        var id = read(as(owner, post("/api/v1/trips").content(body)).andExpect(status().isCreated()), "$.id");
        as(owner, post("/api/v1/trips/" + id + "/publish").content("{\"driverId\": \"%s\"}".formatted(driver))).andExpect(status().isOk());
        return id;
    }

    private String body(Instant departs) {
        return """
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "passengers": 8, "largeBags": 4, "airConditioned": true, "note": "One stop for lunch"}"""
                .formatted(place("Colombo"), place("Trincomalee"), departs);
    }

    private ResultActions send(Person person, String body) throws Exception {
        return as(person, post("/api/v1/private-hires/requests").content(body));
    }

    private String ask(Person person) throws Exception {
        return read(send(person, body(MORNING.plusSeconds(3600))).andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("OPEN")), "$.id");
    }

    private ResultActions sendQuote(String request) throws Exception {
        return as(owner, post("/api/v1/private-hires/quotes").content("""
                {"requestId": "%s", "vehicleId": "%s", "driverId": "%s", "price": 52000, "fuelIncluded": true, "tollsIncluded": true, "parkingIncluded": false,
                 "waitingHoursIncluded": 1, "extraHourPrice": 1200}""".formatted(request, van, driver)));
    }

    private String quoted(String request) throws Exception {
        sendQuote(request).andExpect(status().isCreated());
        return jdbc.sql("SELECT id::text FROM fare_quotes WHERE request_id = ?::uuid AND status = 'OFFERED'").param(request).query(String.class).single();
    }

    private ResultActions accept(Person person, String quote) throws Exception {
        return as(person, post("/api/v1/private-hires/quotes/" + quote + "/accept").content(CONTACT));
    }

    private String accepted(Person person, String quote) throws Exception {
        return read(accept(person, quote).andExpect(status().isOk()), "$.bookingId");
    }

    private ResultActions paid(Person person, String booking) throws Exception {
        var payment = read(as(person, post("/api/v1/payments/initialize").content("{\"bookingId\": \"%s\"}".formatted(booking))).andExpect(status().isOk()), "$.id");
        return as(person, post("/api/v1/payments/" + payment + "/test-result").content("{\"paid\": true}"));
    }

    private ResultActions bookVan(Person person, String trip, int passengers) throws Exception {
        return as(person, post("/api/v1/bookings/full-van").header("Idempotency-Key", UUID.randomUUID().toString()).content("""
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "passengers": %d, "fullName": "Test Passenger", "phone": "+94775550142"}"""
                .formatted(trip, stop(trip, true), stop(trip, false), passengers)));
    }

    private ResultActions bookSeat(Person person, String trip) throws Exception {
        return as(person, post("/api/v1/bookings").header("Idempotency-Key", UUID.randomUUID().toString()).content("""
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s",
                 "passengers": [{"seatNo": 1, "fullName": "Test Passenger", "phone": "+94775550142", "gender": "MALE"}]}"""
                .formatted(trip, stop(trip, true), stop(trip, false))));
    }

    private String state(String trip) {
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
