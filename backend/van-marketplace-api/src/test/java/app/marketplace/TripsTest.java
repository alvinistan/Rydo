package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** Return trips from draft to sale, with everything that must stop a trip that could not be driven. */
class TripsTest extends CompanySteps {

    /** Nine in the morning in Colombo, ten days from now. */
    private static final Instant MORNING = TODAY.plusDays(10).atTime(LocalTime.of(9, 0)).atZone(ZoneId.of("Asia/Colombo")).toInstant();

    private String company;
    private String van;
    private Person driverPerson;
    private String driver;

    @BeforeEach
    void aCompanyThatMaySell() throws Exception {
        company = approvedCompany(owner);
        van = approvedVehicle(owner);
        driverPerson = person("PASSENGER");
        driver = approvedDriver(owner, driverPerson);
    }

    @Test
    void anOwnerWhoOnlySharesACarCannotSellVanTrips() throws Exception {
        var id = draft(MORNING);
        jdbc.sql("UPDATE owners SET car_sharing_only = true WHERE id = ?::uuid").param(company).update();
        as(owner, post("/api/v1/trips/" + id + "/publish").content(driverBody(driver))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CAR_SHARING_ONLY"));
    }

    // ---- writing a trip

    @Test
    void aDraftReservesNothingAndIsNotOnSale() throws Exception {
        var id = draft(MORNING);
        as(owner, get("/api/v1/trips/" + id)).andExpect(jsonPath("$.status").value("DRAFT")).andExpect(jsonPath("$.reference", startsWith("TR-")))
                .andExpect(jsonPath("$.product").value("RETURN_TRIP")).andExpect(jsonPath("$.seats").value(14))
                .andExpect(jsonPath("$.stops", hasSize(2))).andExpect(jsonPath("$.driver").doesNotExist())
                .andExpect(jsonPath("$.commissionPercent").value(10));
        mvc.perform(get("/api/v1/trips/" + id + "/offer")).andExpect(status().isNotFound());
        assertThat(onSale()).doesNotContain(id);
        choices(MORNING).andExpect(jsonPath("$[0].problem").doesNotExist()).andExpect(jsonPath("$[0].drivers[0].problem").doesNotExist());
        // Two drafts at one time are allowed, two trips on sale are not.
        draft(MORNING);
    }

    @Test
    void wrongTripsAreRefusedWithAReason() throws Exception {
        create(trip(Instant.now().minusSeconds(60), "\"seatPrice\": 4500", "SEAT_ONLY", "[]")).andExpect(jsonPath("$.code").value("TIMES_WRONG"));
        create(trip(MORNING.plusSeconds(200L * 86400), "\"seatPrice\": 4500", "SEAT_ONLY", "[]")).andExpect(jsonPath("$.code").value("TIMES_WRONG"));
        create(trip(MORNING, "\"seatPrice\": 4500", "FLEXIBLE", "[]")).andExpect(jsonPath("$.code").value("PRICE_MISSING"));
        create(trip(MORNING, "\"wholeVehiclePrice\": 65000", "SEAT_ONLY", "[]")).andExpect(jsonPath("$.code").value("PRICE_MISSING"));
        create(trip(MORNING, "\"seatPrice\": 0", "SEAT_ONLY", "[]")).andExpect(status().isBadRequest());
        var late = stop("Colombo", "PICKUP", MORNING) + "," + stop("Jaffna", "DROPOFF", MORNING.plusSeconds(9 * 3600));
        create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[" + late + "]")).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
        var onlyOn = stop("Colombo", "PICKUP", MORNING) + "," + stop("Kurunegala", "PICKUP", MORNING.plusSeconds(3600));
        create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[" + onlyOn + "]")).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
    }

    @Test
    void aPriceThatIsNotOfferedIsNotKept() throws Exception {
        var id = id(create(trip(MORNING, "\"seatPrice\": 4500, \"wholeVehiclePrice\": 65000", "SEAT_ONLY", "[]")));
        as(owner, get("/api/v1/trips/" + id)).andExpect(jsonPath("$.wholeVehiclePrice").doesNotExist());
        as(owner, put("/api/v1/trips/" + id).content(trip(MORNING, "\"seatPrice\": 4500, \"wholeVehiclePrice\": 65000", "FLEXIBLE", "[]")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.wholeVehiclePrice").value(65000)).andExpect(jsonPath("$.stops", hasSize(2)));
    }

    // ---- on sale

    @Test
    void passengersFindATripOnSaleWithoutPrivateDetails() throws Exception {
        var id = draft(MORNING);
        SENT.remove(driverPerson.phone());
        publish(id, driver).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("PUBLISHED"))
                .andExpect(jsonPath("$.driver.fullName").value("R. Nathan")).andExpect(jsonPath("$.driver.acknowledged").value(false));
        assertThat(SENT.get(driverPerson.phone())).contains("Colombo - Jaffna");
        assertThat(onSale()).contains(id);

        var answer = mvc.perform(get("/api/v1/trips/" + id + "/offer")).andExpect(status().isOk()).andExpect(jsonPath("$.offer.company").value("Nila Travels"))
                .andExpect(jsonPath("$.offer.freeSeats").value(14)).andExpect(jsonPath("$.offer.seatPrice").value(4500))
                .andExpect(jsonPath("$.offer.wholeVehiclePrice").value(65000)).andExpect(jsonPath("$.offer.refundSteps[0].hoursBefore").value(72))
                .andExpect(jsonPath("$.offer.refundSteps[3].percent").value(50)).andExpect(jsonPath("$.seats", hasSize(14)))
                .andExpect(jsonPath("$.seats[?(@.state != 'AVAILABLE')]", empty())).andReturn().getResponse().getContentAsString();
        assertThat(answer).doesNotContain(driverPerson.phone(), owner.phone(), "Nathan", "Sivan", plate());

        assertThat(jdbc.sql("SELECT to_status FROM status_history WHERE entity_id = ?::uuid ORDER BY created_at").param(id).query(String.class).list())
                .containsExactly("DRAFT", "PUBLISHED");
        as(owner, put("/api/v1/trips/" + id).content(trip(MORNING, "\"seatPrice\": 1", "SEAT_ONLY", "[]"))).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        publish(id, driver).andExpect(status().isConflict());
    }

    @Test
    void searchLooksAtTheStopsTheDayAndTheNumberOfPeople() throws Exception {
        var stops = List.of(stop("Colombo", "PICKUP", MORNING), stop("Kurunegala", "PICKUP", MORNING.plusSeconds(2 * 3600)),
                stop("Vavuniya", "DROPOFF", MORNING.plusSeconds(6 * 3600)), stop("Jaffna", "DROPOFF", MORNING.plusSeconds(8 * 3600)));
        var id = id(create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[" + String.join(",", stops) + "]")));
        publish(id, driver).andExpect(status().isOk());
        assertThat(found("Kurunegala", "Vavuniya", 10, 1)).contains(id);
        assertThat(found("Colombo Central Bus Stand", "Jaffna", 10, 14)).as("a place close to the stop").contains(id);
        assertThat(found("Vavuniya", "Jaffna", 10, 1)).as("nobody gets on in Vavuniya").doesNotContain(id);
        assertThat(found("Jaffna", "Colombo", 10, 1)).as("the other direction").doesNotContain(id);
        assertThat(found("Colombo", "Jaffna", 9, 1)).doesNotContain(id);
        assertThat(found("Colombo", "Jaffna", 10, 15)).as("more people than seats").doesNotContain(id);
        search("Colombo", "Colombo", 10, 1).andExpect(jsonPath("$.code").value("SAME_PLACE"));
        search("Colombo", "Jaffna", 10, 0).andExpect(status().isBadRequest());
    }

    @Test
    void aTripDisappearsWhenItsCompanyVanOrDriverIsStopped() throws Exception {
        var id = draft(MORNING);
        publish(id, driver).andExpect(status().isOk());
        for (var stopped : List.of(List.of("owners", company), List.of("vehicles", van), List.of("drivers", driver))) {
            decide(stopped.getFirst(), stopped.getLast(), "{\"decision\": \"SUSPEND\", \"message\": \"Check\"}").andExpect(status().isOk());
            assertThat(onSale()).as(stopped.getFirst()).doesNotContain(id);
            mvc.perform(get("/api/v1/trips/" + id + "/offer")).andExpect(status().isNotFound());
            decide(stopped.getFirst(), stopped.getLast(), "{\"decision\": \"RESTORE\"}").andExpect(status().isOk());
            assertThat(onSale()).contains(id);
        }
    }

    // ---- what must be approved

    @Test
    void onlyAnApprovedCompanyWithAnApprovedVanAndDriverSells() throws Exception {
        var newcomer = person("PASSENGER");
        registerCompany(newcomer);
        var theirVan = vehicle(newcomer, 14);
        var theirDriver = invite(newcomer, person("PASSENGER"));
        var theirs = id(as(newcomer, post("/api/v1/trips").content(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[]", theirVan))));
        as(newcomer, post("/api/v1/trips/" + theirs + "/publish").content(driverBody(theirDriver))).andExpect(jsonPath("$.code").value("COMPANY_NOT_VERIFIED"));

        var unchecked = vehicle(owner, 14);
        var id = id(create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[]", unchecked)));
        publish(id, driver).andExpect(jsonPath("$.code").value("VEHICLE_CANNOT_TRAVEL"));

        var good = draft(MORNING);
        var invited = invite(owner, person("PASSENGER"));
        publish(good, invited).andExpect(jsonPath("$.code").value("DRIVER_CANNOT_DRIVE"));
        publish(good, theirDriver).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("DRIVER_NOT_FOUND"));
        decide("drivers", driver, "{\"decision\": \"SUSPEND\", \"message\": \"Accident\"}").andExpect(status().isOk());
        publish(good, driver).andExpect(jsonPath("$.code").value("DRIVER_CANNOT_DRIVE"));
        choices(MORNING).andExpect(jsonPath("$[0].drivers[?(@.id == '" + driver + "')].problem").value("NOT_APPROVED"));
        as(owner, get("/api/v1/trips/" + good)).andExpect(jsonPath("$.status").value("DRAFT"));
    }

    @Test
    void papersMustLastUntilTheTripEnds() throws Exception {
        var id = draft(MORNING);
        jdbc.sql("UPDATE vehicle_documents SET expires_on = ? WHERE vehicle_id = ?::uuid AND document_type = 'INSURANCE'").params(TODAY.plusDays(9), van).update();
        publish(id, driver).andExpect(jsonPath("$.code").value("VEHICLE_CANNOT_TRAVEL"));
        choices(MORNING).andExpect(jsonPath("$[0].problem").value("PAPERS_END"));
        jdbc.sql("UPDATE vehicle_documents SET expires_on = ? WHERE vehicle_id = ?::uuid AND document_type = 'INSURANCE'").params(TODAY.plusDays(10), van).update();
        publish(id, driver).andExpect(status().isOk());
    }

    @Test
    void nobodyReachesATripOfAnotherCompany() throws Exception {
        var id = draft(MORNING);
        var stranger = person("PASSENGER");
        approvedCompany(stranger);
        for (var request : List.of(
                get("/api/v1/trips/" + id), put("/api/v1/trips/" + id).content(trip(MORNING, "\"seatPrice\": 1", "SEAT_ONLY", "[]")),
                post("/api/v1/trips/" + id + "/publish").content(driverBody(driver)), post("/api/v1/trips/" + id + "/unpublish"),
                post("/api/v1/trips/" + id + "/cancel").content("{\"reason\": \"x\"}"),
                post("/api/v1/trips/" + id + "/assignments/replace-driver").content("{\"driverId\": \"%s\", \"reason\": \"x\"}".formatted(driver)))) {
            as(stranger, request).andExpect(status().isNotFound());
        }
        as(stranger, post("/api/v1/trips").content(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[]"))).andExpect(jsonPath("$.code").value("VEHICLE_NOT_FOUND"));
        as(stranger, get("/api/v1/trips")).andExpect(jsonPath("$", empty()));
        mvc.perform(get("/api/v1/trips")).andExpect(status().isUnauthorized());
    }

    // ---- one van and one driver at a time

    @Test
    void theVanAndTheDriverAreReservedUntilHalfAnHourAfterArrival() throws Exception {
        publish(draft(MORNING), driver).andExpect(status().isOk());
        var second = approvedDriver(owner, person("PASSENGER"));
        choices(MORNING.plusSeconds(8 * 3600)).andExpect(jsonPath("$[0].problem").value("BUSY"))
                .andExpect(jsonPath("$[0].drivers[?(@.id == '" + driver + "')].problem").value("BUSY"))
                .andExpect(jsonPath("$[0].drivers[?(@.id == '" + second + "')].problem", not(hasItem("BUSY"))));
        publish(draft(MORNING.plusSeconds(8 * 3600 + 1799)), second).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VEHICLE_BUSY"));
        var other = approvedVehicle(owner);
        var sameDriver = id(create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[]", other)));
        publish(sameDriver, driver).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("DRIVER_BUSY"));
        publish(draft(MORNING.plusSeconds(8 * 3600 + 1800)), driver).andExpect(status().isOk());
    }

    @Test
    void twentyTripsForOneVanAtOnceGiveOneTrip() throws Exception {
        var ids = new ArrayList<String>();
        for (int i = 0; i < 20; i++) {
            ids.add(draft(MORNING.plusSeconds(i * 60L)));
        }
        try (var pool = Executors.newFixedThreadPool(20)) {
            var answers = pool.invokeAll(ids.stream().map(id -> (Callable<Integer>) () -> publish(id, driver).andReturn().getResponse().getStatus()).toList());
            var codes = new ArrayList<Integer>();
            for (var answer : answers) {
                codes.add(answer.get());
            }
            assertThat(codes.stream().filter(code -> code == 200)).hasSize(1);
            assertThat(codes.stream().filter(code -> code == 409)).hasSize(19);
        }
    }

    @Test
    void daysOffAndTripsExcludeEachOther() throws Exception {
        var day = TODAY.plusDays(10);
        var leave = "{\"from\": \"%s\", \"to\": \"%s\"}".formatted(day, day);
        var id = draft(MORNING);
        publish(id, driver).andExpect(status().isOk());
        as(owner, post("/api/v1/drivers/" + driver + "/availability").content(leave)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("DRIVER_HAS_TRIPS"));
        as(owner, post("/api/v1/trips/" + id + "/unpublish")).andExpect(status().isOk());
        as(owner, post("/api/v1/drivers/" + driver + "/availability").content(leave)).andExpect(status().isCreated());
        publish(id, driver).andExpect(jsonPath("$.code").value("DRIVER_CANNOT_DRIVE"));
        choices(MORNING).andExpect(jsonPath("$[0].drivers[0].problem").value("AWAY"));
    }

    // ---- changes

    @Test
    void aTripIsTakenOffSaleChangedAndSoldAgain() throws Exception {
        var id = draft(MORNING);
        publish(id, driver).andExpect(status().isOk());
        SENT.remove(driverPerson.phone());
        as(owner, post("/api/v1/trips/" + id + "/unpublish")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.driver").doesNotExist());
        assertThat(SENT.get(driverPerson.phone())).contains("no longer yours");
        assertThat(onSale()).doesNotContain(id);
        as(owner, put("/api/v1/trips/" + id).content(trip(MORNING, "\"seatPrice\": 4800", "SEAT_ONLY", "[]"))).andExpect(jsonPath("$.seatPrice").value(4800));
        publish(id, driver).andExpect(status().isOk()).andExpect(jsonPath("$.seatsBooked").value(0));
    }

    @Test
    void aCancelledTripFreesTheVanAndStaysInTheRecords() throws Exception {
        var id = draft(MORNING);
        publish(id, driver).andExpect(status().isOk());
        as(owner, post("/api/v1/trips/" + id + "/cancel").content("{\"reason\": \" \"}")).andExpect(status().isBadRequest());
        as(owner, post("/api/v1/trips/" + id + "/cancel").content("{\"reason\": \"Engine\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
        as(owner, get("/api/v1/trips")).andExpect(jsonPath("$[*].id", hasItem(id)));
        publish(id, driver).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        publish(draft(MORNING), driver).andExpect(status().isOk());
    }

    @Test
    void replacingADriverIsRecordedAndBothAreTold() throws Exception {
        var id = draft(MORNING);
        publish(id, driver).andExpect(status().isOk());
        var otherPerson = person("PASSENGER");
        var other = approvedDriver(owner, otherPerson);
        SENT.clear();
        as(owner, post("/api/v1/trips/" + id + "/assignments/replace-driver").content("{\"driverId\": \"%s\"}".formatted(other))).andExpect(status().isBadRequest());
        as(owner, post("/api/v1/trips/" + id + "/assignments/replace-driver").content("{\"driverId\": \"%s\", \"reason\": \"Ill\"}".formatted(other)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.driver.id").value(other));
        assertThat(SENT.get(driverPerson.phone())).contains("no longer yours");
        assertThat(SENT.get(otherPerson.phone())).contains("New trip");
        assertThat(jdbc.sql("SELECT action || ':' || coalesce(reason, '') FROM driver_assignment_history WHERE trip_id = ?::uuid ORDER BY 1").param(id)
                .query(String.class).list()).containsExactly("ASSIGN:", "REPLACE:Ill");
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id = ?::uuid").param(id).query(String.class).list()).contains("REPLACE_DRIVER");
        // The first driver is free again.
        var second = id(create(trip(MORNING, "\"seatPrice\": 4500", "SEAT_ONLY", "[]", approvedVehicle(owner))));
        publish(second, driver).andExpect(status().isOk());
    }

    // ---- steps

    private String draft(Instant departs) throws Exception {
        return id(create(trip(departs, "\"seatPrice\": 4500, \"wholeVehiclePrice\": 65000", "FLEXIBLE", "[]")));
    }

    private ResultActions create(String body) throws Exception {
        return as(owner, post("/api/v1/trips").content(body));
    }

    private static String id(ResultActions created) throws Exception {
        return JsonPath.read(created.andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$.id");
    }

    private ResultActions publish(String id, String driverId) throws Exception {
        return as(owner, post("/api/v1/trips/" + id + "/publish").content(driverBody(driverId)));
    }

    private static String driverBody(String driverId) {
        return "{\"driverId\": \"%s\"}".formatted(driverId);
    }

    private String trip(Instant departs, String prices, String mode, String stops) {
        return trip(departs, prices, mode, stops, van);
    }

    /** Colombo to Jaffna in eight hours. */
    private String trip(Instant departs, String prices, String mode, String stops, String vehicle) {
        return """
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": %s, "vehicleId": "%s", "mode": "%s", %s,
                 "acceptsTransfers": true}""".formatted(place("Colombo"), place("Jaffna"), departs, departs.plusSeconds(8 * 3600), stops, vehicle, mode, prices);
    }

    private String stop(String place, String kind, Instant at) {
        return "{\"placeId\": \"%s\", \"kind\": \"%s\", \"at\": \"%s\"}".formatted(place(place), kind, at);
    }

    private ResultActions choices(Instant departs) throws Exception {
        return as(owner, get("/api/v1/trips/vans").param("departsAt", departs.toString()).param("arrivesAt", departs.plusSeconds(8 * 3600).toString()))
                .andExpect(status().isOk());
    }

    private List<String> onSale() throws Exception {
        return found("Colombo", "Jaffna", 10, 1);
    }

    private List<String> found(String from, String to, int days, int people) throws Exception {
        return JsonPath.read(search(from, to, days, people).andExpect(status().isOk()).andReturn().getResponse().getContentAsString(), "$[*].id");
    }

    private ResultActions search(String from, String to, int days, int people) throws Exception {
        return mvc.perform(get("/api/v1/trips/search").param("from", place(from).toString()).param("to", place(to).toString())
                .param("date", TODAY.plusDays(days).toString()).param("passengers", String.valueOf(people)));
    }

    private UUID place(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND geo IS NOT NULL").param(name).query(UUID.class).single();
    }

    private String plate() {
        return jdbc.sql("SELECT registration_number FROM vehicles WHERE id = ?::uuid").param(van).query(String.class).single();
    }
}
