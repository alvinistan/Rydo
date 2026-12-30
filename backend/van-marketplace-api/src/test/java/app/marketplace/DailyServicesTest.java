package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** A recurring service writes one trip for each day, and changes only the days without passengers. */
class DailyServicesTest extends CompanySteps {

    private static final String DAILY = "[1,2,3,4,5,6,7]";

    private String company;
    private String van;
    private Person driverPerson;
    private String driver;

    @BeforeEach
    void aCompanyWithAMainDriver() throws Exception {
        company = approvedCompany(owner);
        van = approvedVehicle(owner);
        driverPerson = person("PASSENGER");
        driver = approvedDriver(owner, driverPerson);
        assign(van, "primary", driver).andExpect(status().is2xxSuccessful());
        SENT.clear();
    }

    @Test
    void theNextDaysGoOnSaleEachWithItsOwnSeats() throws Exception {
        var id = start(plan(DAILY, day(1), null, 4500, van));
        service(id).andExpect(jsonPath("$.status").value("ACTIVE")).andExpect(jsonPath("$.leaves").value("08:00"))
                .andExpect(jsonPath("$.days", hasSize(30))).andExpect(jsonPath("$.days[?(@.status != 'PUBLISHED')]", empty()))
                .andExpect(jsonPath("$.days[?(@.asPlanned == false)]", empty())).andExpect(jsonPath("$.days[0].seats").value(14));
        assertThat(jdbc.sql("SELECT count(*) FROM trip_seats s JOIN trips t ON t.id = s.trip_id WHERE t.scheduled_service_id = ?::uuid").param(id)
                .query(Integer.class).single()).isEqualTo(30 * 14);
        assertThat(SENT.get(driverPerson.phone())).as("one message for all days").contains("Jaffna - Colombo", "30 trips", "08:00");
        mvc.perform(get("/api/v1/trips/search").param("from", place("Jaffna")).param("to", place("Colombo")).param("date", day(5).toString())
                .param("product", "SCHEDULED")).andExpect(jsonPath("$[?(@.id == '" + trip(id, day(5)) + "')]", hasSize(1)));
    }

    @Test
    void onlyTheChosenWeekdaysBetweenTheFirstAndTheLastDayRun() throws Exception {
        var id = start(plan("[1,5]", day(3), day(20), 4500, van));
        var dates = dates(id);
        assertThat(dates).isNotEmpty().allMatch(date -> date.getDayOfWeek() == DayOfWeek.MONDAY || date.getDayOfWeek() == DayOfWeek.FRIDAY)
                .allMatch(date -> !date.isBefore(day(3)) && !date.isAfter(day(20)));
        assertThat(dates).hasSize((int) day(3).datesUntil(day(21)).filter(d -> d.getDayOfWeek() == DayOfWeek.MONDAY || d.getDayOfWeek() == DayOfWeek.FRIDAY).count());
    }

    @Test
    void wrongPlansAreRefused() throws Exception {
        create(plan(DAILY, day(5), day(4), 4500, van)).andExpect(jsonPath("$.code").value("SERVICE_DATES_WRONG"));
        create(plan("[]", day(1), null, 4500, van)).andExpect(status().isBadRequest());
        create(plan("[8]", day(1), null, 4500, van)).andExpect(status().isBadRequest());
        create(plan(DAILY, day(1), null, 0, van)).andExpect(status().isBadRequest());
        create(plan(DAILY, day(1), null, 4500, UUID.randomUUID().toString())).andExpect(jsonPath("$.code").value("VEHICLE_NOT_FOUND"));
        create(plan(DAILY, day(1), null, 4500, van).replace("\"stops\": []",
                "\"stops\": [{\"placeId\": \"%s\", \"pickup\": true, \"minutes\": 600}]".formatted(place("Vavuniya")))).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
        create(plan(DAILY, day(1), null, 4500, van).replace("08:00", "25:00")).andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT count(*) FROM scheduled_services WHERE owner_id = ?::uuid").param(company).query(Integer.class).single()).isZero();
    }

    @Test
    void aDayWithoutAFreeDriverIsShownAndTheOthersAreSold() throws Exception {
        as(owner, post("/api/v1/drivers/" + driver + "/availability").content("{\"from\": \"%s\", \"to\": \"%s\"}".formatted(day(4), day(4))))
                .andExpect(status().isCreated());
        var id = start(plan(DAILY, day(1), day(10), 4500, van));
        service(id).andExpect(jsonPath("$.days", hasSize(10))).andExpect(jsonPath("$.days[3].problem").value("NO_DRIVER"))
                .andExpect(jsonPath("$.days[3].tripId").doesNotExist()).andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(9)));

        var backup = approvedDriver(owner, person("PASSENGER"));
        assign(van, "backup", backup).andExpect(status().is2xxSuccessful());
        as(owner, post("/api/v1/scheduled-services/" + id + "/generate-trips")).andExpect(status().isOk())
                .andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(10)));
        as(owner, get("/api/v1/trips/" + trip(id, day(4)))).andExpect(jsonPath("$.driver.id").value(backup));
        as(owner, get("/api/v1/trips/" + trip(id, day(5)))).andExpect(jsonPath("$.driver.id").value(driver));
    }

    @Test
    void aVanCannotRunTwoServicesAtOneTime() throws Exception {
        start(plan(DAILY, day(1), day(5), 4500, van));
        var second = start(plan(DAILY, day(1), day(6), 4500, van));
        service(second).andExpect(jsonPath("$.days[?(@.problem == 'VAN_BUSY')]", hasSize(5))).andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(1)));
    }

    @Test
    void aChangeReachesFreeDaysAndNotTheBookedOne() throws Exception {
        var id = start(plan(DAILY, day(1), day(6), 4500, van));
        var booked = trip(id, day(2));
        var free = trip(id, day(3));
        book(booked);
        SENT.clear();
        change(id, plan(DAILY, day(1), day(5), 4800, van)).andExpect(status().isOk())
                .andExpect(jsonPath("$.days", hasSize(5))).andExpect(jsonPath("$.days[1].seatsBooked").value(1))
                .andExpect(jsonPath("$.days[1].asPlanned").value(false)).andExpect(jsonPath("$.days[?(@.asPlanned == false)]", hasSize(1)));
        assertThat(price(booked)).isEqualTo(4500);
        assertThat(price(free)).as("the same trip with the new price").isEqualTo(4800);
        assertThat(trip(id, day(3))).isEqualTo(free);
        assertThat(jdbc.sql("SELECT status FROM trips WHERE scheduled_service_id = ?::uuid AND service_date = ?").params(id, day(6)).query(String.class).single())
                .isEqualTo("WITHDRAWN");
        assertThat(SENT.get(driverPerson.phone())).contains("4 trips").doesNotContain("no longer");
        // Saving the same plan again changes nothing.
        SENT.clear();
        change(id, plan(DAILY, day(1), day(5), 4800, van)).andExpect(status().isOk());
        assertThat(SENT).isEmpty();
    }

    @Test
    void aPauseTakesFreeDaysOffSaleAndBringsThemBack() throws Exception {
        var id = start(plan(DAILY, day(1), day(5), 4500, van));
        var booked = trip(id, day(2));
        book(booked);
        as(owner, post("/api/v1/scheduled-services/" + id + "/pause")).andExpect(jsonPath("$.status").value("PAUSED"))
                .andExpect(jsonPath("$.days", hasSize(1))).andExpect(jsonPath("$.days[0].tripId").value(booked));
        assertThat(SENT.get(driverPerson.phone())).contains("no longer yours");
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE resource_id = ?::uuid").param(van).query(Integer.class).single()).isEqualTo(1);
        as(owner, post("/api/v1/scheduled-services/" + id + "/generate-trips")).andExpect(jsonPath("$.days", hasSize(1)));
        as(owner, post("/api/v1/scheduled-services/" + id + "/resume")).andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(5)));
    }

    @Test
    void aDayThatTheCompanyCancelledDoesNotComeBack() throws Exception {
        var id = start(plan(DAILY, day(1), day(5), 4500, van));
        var holiday = trip(id, day(3));
        as(owner, post("/api/v1/trips/" + holiday + "/cancel").content("{\"reason\": \"Holiday\"}")).andExpect(status().isOk());
        change(id, plan(DAILY, day(1), day(5), 4800, van)).andExpect(jsonPath("$.days[2].status").value("CANCELLED"))
                .andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(4)));
    }

    @Test
    void aTripOfAServiceStaysOnItsDay() throws Exception {
        var id = start(plan(DAILY, day(1), day(2), 4500, van));
        var one = trip(id, day(1));
        as(owner, post("/api/v1/trips/" + one + "/unpublish")).andExpect(status().isOk());
        var moved = """
                {"fromId": "%s", "toId": "%s", "departsAt": "%sT02:30:00Z", "arrivesAt": "%sT10:30:00Z", "stops": [], "vehicleId": "%s",
                 "mode": "SEAT_ONLY", "seatPrice": 4500, "acceptsTransfers": true}""";
        as(owner, put("/api/v1/trips/" + one).content(moved.formatted(place("Jaffna"), place("Colombo"), day(3), day(3), van)))
                .andExpect(jsonPath("$.code").value("SERVICE_DAY_FIXED"));
        as(owner, put("/api/v1/trips/" + one).content(moved.formatted(place("Jaffna"), place("Colombo"), day(1), day(1), van))).andExpect(status().isOk());
    }

    @Test
    void savingAtTheSameTimeGivesOneTripForEachDay() throws Exception {
        var id = start(plan(DAILY, day(1), day(5), 4500, van));
        try (var pool = Executors.newFixedThreadPool(8)) {
            var answers = pool.invokeAll(java.util.stream.IntStream.range(0, 8).mapToObj(i -> (Callable<Integer>) () ->
                    change(id, plan(DAILY, day(1), day(5), 4500 + i, van)).andReturn().getResponse().getStatus()).toList());
            for (var answer : answers) {
                assertThat(answer.get()).isEqualTo(200);
            }
        }
        assertThat(jdbc.sql("SELECT count(*) FILTER (WHERE status = 'PUBLISHED') || '/' || count(*) || '/' || count(DISTINCT seat_price) FROM trips WHERE scheduled_service_id = ?::uuid")
                .param(id).query(String.class).single()).isEqualTo("5/5/1");
        assertThat(jdbc.sql("SELECT count(DISTINCT t.seat_price = s.seat_price) FROM trips t JOIN scheduled_services s ON s.id = t.scheduled_service_id WHERE s.id = ?::uuid AND t.seat_price = s.seat_price")
                .param(id).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void anotherCompanyAndACompanyWithoutApprovalCannotUseIt() throws Exception {
        var id = start(plan(DAILY, day(1), day(2), 4500, van));
        var stranger = person("PASSENGER");
        registerCompany(stranger);
        as(stranger, post("/api/v1/scheduled-services").content(body(plan(DAILY, day(1), null, 4500, van)))).andExpect(jsonPath("$.code").value("COMPANY_NOT_VERIFIED"));
        for (var request : List.of(get("/api/v1/scheduled-services/" + id), post("/api/v1/scheduled-services/" + id + "/generate-trips"))) {
            as(stranger, request).andExpect(status().isNotFound());
        }
        var approved = person("PASSENGER");
        approvedCompany(approved);
        for (var request : List.of(
                put("/api/v1/scheduled-services/" + id).content(plan(DAILY, day(1), null, 1, van)), post("/api/v1/scheduled-services/" + id + "/pause"),
                post("/api/v1/scheduled-services/" + id + "/resume"))) {
            as(approved, request).andExpect(status().isNotFound());
        }
        as(approved, get("/api/v1/scheduled-services")).andExpect(jsonPath("$", empty()));
        mvc.perform(get("/api/v1/scheduled-services")).andExpect(status().isUnauthorized());
    }

    // ---- steps

    private static LocalDate day(int days) {
        return TODAY.plusDays(days);
    }

    private String plan(String weekdays, LocalDate starts, LocalDate ends, int price, String vehicle) {
        return """
                {"weekdays": %s, "startsOn": "%s", %s "leaves": "08:00", "minutes": 480, "vehicleId": "%s", "seatPrice": %d, "acceptsTransfers": true,
                 "stops": []}""".formatted(weekdays, starts, ends == null ? "" : "\"endsOn\": \"" + ends + "\",", vehicle, price);
    }

    private String body(String plan) {
        return "{\"fromId\": \"%s\", \"toId\": \"%s\", \"plan\": %s}".formatted(place("Jaffna"), place("Colombo"), plan);
    }

    private ResultActions create(String plan) throws Exception {
        return as(owner, post("/api/v1/scheduled-services").content(body(plan)));
    }

    private String start(String plan) throws Exception {
        return JsonPath.read(create(plan).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$.id");
    }

    private ResultActions change(String id, String plan) throws Exception {
        return as(owner, put("/api/v1/scheduled-services/" + id).content(plan));
    }

    private ResultActions service(String id) throws Exception {
        return as(owner, get("/api/v1/scheduled-services/" + id)).andExpect(status().isOk());
    }

    private String trip(String service, LocalDate date) {
        return jdbc.sql("SELECT id FROM trips WHERE scheduled_service_id = ?::uuid AND service_date = ?").params(service, date).query(String.class).single();
    }

    private List<LocalDate> dates(String service) {
        return jdbc.sql("SELECT service_date FROM trips WHERE scheduled_service_id = ?::uuid ORDER BY 1").param(service).query(LocalDate.class).list();
    }

    private int price(String trip) {
        return jdbc.sql("SELECT seat_price::int FROM trips WHERE id = ?::uuid").param(trip).query(Integer.class).single();
    }

    private String place(String name) {
        return jdbc.sql("SELECT id FROM locations WHERE name_en = ? AND geo IS NOT NULL").param(name).query(String.class).single();
    }

    /** One seat sold, until the booking has an API of its own. */
    private void book(String trip) {
        var booking = jdbc.sql("""
                INSERT INTO bookings (reference, trip_id, original_trip_id, passenger_id, booking_type, payment_method, fare_amount, fare_breakdown,
                  commission_rule_id, cancellation_rule_id, transfer_notice_version, status)
                SELECT 'T-' || t.id, t.id, t.id, ?, 'SEAT', 'ONLINE', t.seat_price, '{}', (business_rule('COMMISSION', t.owner_id, t.product_type, now())).id,
                       (business_rule('CANCELLATION', t.owner_id, t.product_type, now())).id, '1', 'CONFIRMED'
                FROM trips t WHERE t.id = ?::uuid RETURNING id
                """).params(owner.id(), trip).query(UUID.class).single();
        jdbc.sql("UPDATE trip_seats SET state = 'BOOKED', booking_id = ? WHERE trip_id = ?::uuid AND seat_no = 1").params(booking, trip).update();
    }
}
