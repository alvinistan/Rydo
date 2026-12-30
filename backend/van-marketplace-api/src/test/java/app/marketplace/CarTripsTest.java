package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** Shared trips from the draft of the owner to the search of the passenger. */
class CarTripsTest extends CompanySteps {

    private static final String MINE = "/api/v1/car-sharing/owner/trips";
    private static final String PLANS = "/api/v1/car-sharing/owner/plans";
    private static final String SEARCH = "/api/v1/car-sharing/trips";

    private String car;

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
        jdbc.sql("UPDATE cs_trips SET status = 'CANCELLED' WHERE status IN ('DRAFT','PUBLISHED')").update();
        jdbc.sql("INSERT INTO cs_openings (open, changed_by) VALUES (false, ?)").param(admin.id()).update();
        jdbc.sql("UPDATE cs_approvals SET ended_at = now(), ended_by = ?, end_reason = 'Test over' WHERE ended_at IS NULL").param(admin.id()).update();
    }

    @Test
    void anOwnerPublishesAndAPassengerFindsIt() throws Exception {
        var id = draft(2, 3);
        assertThat(occupancies(id)).isZero();
        find(2, 1).andExpect(status().isOk()).andExpect(jsonPath("$", empty()));
        publish(id).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("PUBLISHED")).andExpect(jsonPath("$.seats").value(3))
                .andExpect(jsonPath("$.stops", hasSize(3))).andExpect(jsonPath("$.commissionPercent").value(10)).andExpect(jsonPath("$.problem").doesNotExist());
        assertThat(occupancies(id)).as("the car and the driver are taken").isEqualTo(2);

        find(2, 3).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].owner").value("R. Nathan")).andExpect(jsonPath("$[0].freeSeats").value(3))
                .andExpect(jsonPath("$[0].seatPrice").value(4500)).andExpect(jsonPath("$[0].wishes[0]").value("NO_SMOKING"));
        find(2, 4).andExpect(jsonPath("$", empty()));
        find(3, 1).andExpect(jsonPath("$", empty()));
        search("Vavuniya", "Jaffna", 2, 1).andExpect(jsonPath("$[0].pickup.place.nameEn").value("Vavuniya"));
        search("Jaffna", "Colombo", 2, 1).andExpect(jsonPath("$", empty()));
        mvc.perform(get(SEARCH).param("from", place("Jaffna")).param("to", place("Jaffna")).param("date", day(2).toString()))
                .andExpect(jsonPath("$.code").value("SAME_PLACE"));

        var plate = jdbc.sql("SELECT registration_number FROM vehicles WHERE id = ?::uuid").param(car).query(String.class).single();
        mvc.perform(get(SEARCH + "/" + id)).andExpect(status().isOk()).andExpect(jsonPath("$.seats", hasSize(3))).andExpect(jsonPath("$.stops", hasSize(3)))
                .andExpect(jsonPath("$.ownerSince").value(TODAY.toString()))
                .andExpect(content().string(not(containsString(plate)))).andExpect(content().string(not(containsString(owner.phone()))))
                .andExpect(content().string(not(containsString("Sivan"))));
    }

    @Test
    void nothingIsShownOrPublishedWhileCarSharingIsClosed() throws Exception {
        var shown = draft(2, 3);
        publish(shown).andExpect(status().isOk());
        var waiting = draft(3, 3);
        open(false);
        find(2, 1).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CAR_SHARING_CLOSED"));
        mvc.perform(get(SEARCH + "/" + shown)).andExpect(status().isConflict());
        publish(waiting).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CAR_TRIP_CLOSED"));
        trip(waiting).andExpect(jsonPath("$.problem").value("CLOSED"));
        open(true);
        find(2, 1).andExpect(jsonPath("$", hasSize(1)));
        // Open today, but the approvals end before this day.
        publish(draft(70, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_CLOSED"));
    }

    @Test
    void theWayBackIsATripOfItsOwn() throws Exception {
        var answer = as(owner, post(MINE).content("{\"journey\": %s, \"departsAt\": \"%s\", \"returnsAt\": \"%s\"}".formatted(journey(3, 4500), at(2), at(4))))
                .andExpect(status().isCreated()).andExpect(jsonPath("$", hasSize(2))).andExpect(jsonPath("$[1].from.nameEn").value("Jaffna"))
                .andExpect(jsonPath("$[1].stops[1].at").value(at(4).plusSeconds(180 * 60).toString())).andReturn().getResponse().getContentAsString();
        String there = JsonPath.read(answer, "$[0].id");
        String back = JsonPath.read(answer, "$[1].id");
        assertThat(JsonPath.<String>read(answer, "$[1].returnOfId")).isEqualTo(there);
        publish(back).andExpect(status().isOk());
        trip(there).andExpect(jsonPath("$.status").value("DRAFT"));
        search("Jaffna", "Colombo", 4, 1).andExpect(jsonPath("$[0].id").value(back));
        as(owner, post(MINE).content("{\"journey\": %s, \"departsAt\": \"%s\", \"returnsAt\": \"%s\"}".formatted(journey(3, 4500), at(2), at(2).plusSeconds(60))))
                .andExpect(jsonPath("$.code").value("RETURN_TOO_EARLY"));
    }

    @Test
    void oneCarAndDriverAreNeverOnTwoTripsAtOnce() throws Exception {
        publish(draft(2, 3)).andExpect(status().isOk());
        publish(draft(2, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_BUSY"));
        var other = approvedCar(owner, 2);
        choices(2).andExpect(jsonPath("$.cars", hasSize(2))).andExpect(jsonPath("$.cars[?(@.problem == 'BUSY')]", hasSize(2)))
                .andExpect(jsonPath("$.mostDetourKm").value(20)).andExpect(jsonPath("$.lowestPrice").doesNotExist());
        choices(5).andExpect(jsonPath("$.cars[?(@.id == '" + other + "')].mostSeats").value(2)).andExpect(jsonPath("$.cars[0].problem").doesNotExist());
        // The calendar is shared with the van services.
        jdbc.sql("INSERT INTO occupancies VALUES ('VEHICLE', ?::uuid, 'VAN', gen_random_uuid(), tstzrange(?::timestamptz, ?::timestamptz))")
                .params(car, at(5).toString(), at(6).toString()).update();
        publish(draft(5, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_BUSY"));
        as(owner, post("/api/v1/drivers/%s/availability".formatted(driver())).content("{\"from\": \"%s\", \"to\": \"%s\"}".formatted(day(8), day(8))))
                .andExpect(status().isCreated());
        publish(draft(8, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_DRIVER_AWAY"));
    }

    @Test
    void theOwnerChangesPriceSeatsAndTheTripItself() throws Exception {
        var id = draft(2, 2);
        as(owner, put(MINE + "/" + id).content("{\"journey\": %s, \"departsAt\": \"%s\"}".formatted(journey(1, 4000), at(3)))).andExpect(status().isOk())
                .andExpect(jsonPath("$.seats").value(1)).andExpect(jsonPath("$.mostSeats").value(3)).andExpect(jsonPath("$.departsAt").value(at(3).toString()));
        publish(id).andExpect(status().isOk());
        as(owner, put(MINE + "/" + id).content("{\"journey\": %s, \"departsAt\": \"%s\"}".formatted(journey(1, 4000), at(3))))
                .andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        as(owner, put(MINE + "/" + id + "/seats").content("{\"seats\": 3}")).andExpect(jsonPath("$.seats").value(3));
        as(owner, put(MINE + "/" + id + "/seats").content("{\"seats\": 4}")).andExpect(jsonPath("$.code").value("CAR_TRIP_TOO_MANY_SEATS"));
        as(owner, put(MINE + "/" + id + "/price").content("{\"seatPrice\": 4200.50, \"negotiable\": false}")).andExpect(jsonPath("$.seatPrice").value(4200.50));
        find(3, 3).andExpect(jsonPath("$[0].seatPrice").value(4200.50)).andExpect(jsonPath("$[0].negotiable").value(false));

        as(owner, post(MINE + "/" + id + "/unpublish")).andExpect(jsonPath("$.status").value("DRAFT"));
        assertThat(occupancies(id)).isZero();
        publish(id).andExpect(status().isOk());
        as(owner, post(MINE + "/" + id + "/cancel")).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(occupancies(id)).isZero();
        publish(id).andExpect(jsonPath("$.code").value("TRIP_STATUS_WRONG"));
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_type = 'CAR_TRIP' AND entity_id = ?::uuid ORDER BY created_at").param(id)
                .query(String.class).list()).containsExactly("CREATE", "UPDATE", "PUBLISH", "SEATS", "PRICE", "UNPUBLISH", "PUBLISH", "CANCEL");
    }

    @Test
    void wrongTripsAreRefused() throws Exception {
        create(journey(4, 4500), at(2)).andExpect(jsonPath("$.code").value("CAR_TRIP_TOO_MANY_SEATS"));
        create(journey(3, 4500), Instant.now().minusSeconds(60)).andExpect(jsonPath("$.code").value("TIMES_WRONG"));
        create(journey(3, 4500).replace(place("Jaffna"), place("Colombo")), at(2)).andExpect(jsonPath("$.code").value("SAME_PLACE"));
        create(journey(3, 4500).replace("\"minutes\": 270", "\"minutes\": 999"), at(2)).andExpect(jsonPath("$.code").value("STOPS_WRONG"));
        create(journey(3, 4500).replace(car, UUID.randomUUID().toString()), at(2)).andExpect(jsonPath("$.code").value("VEHICLE_NOT_FOUND"));
        create(journey(3, 0), at(2)).andExpect(status().isBadRequest());
        var far = JsonPath.<String>read(create(journey(3, 4500).replace("\"detourKm\": 5", "\"detourKm\": 21"), at(2)).andReturn().getResponse().getContentAsString(), "$[0].id");
        publish(far).andExpect(jsonPath("$.code").value("CAR_TRIP_DETOUR_TOO_LONG"));
    }

    @Test
    void nobodyTouchesTheTripOfAnotherPerson() throws Exception {
        var id = draft(2, 3);
        var stranger = person("PASSENGER");
        as(stranger, get(MINE)).andExpect(status().isOk()).andExpect(jsonPath("$", empty()));
        as(stranger, get(PLANS)).andExpect(jsonPath("$", empty()));
        registerCompany(stranger);
        as(stranger, get(MINE + "/" + id)).andExpect(status().isNotFound());
        as(stranger, post(MINE + "/" + id + "/publish")).andExpect(status().isNotFound());
        as(stranger, post(MINE).content("{\"journey\": %s, \"departsAt\": \"%s\"}".formatted(journey(3, 4500), at(2)))).andExpect(status().isNotFound());
        var plan = plan("[1,2,3,4,5,6,7]", day(1), day(2));
        as(stranger, get(PLANS + "/" + plan)).andExpect(status().isNotFound());
        as(stranger, post(PLANS + "/" + plan + "/end")).andExpect(status().isNotFound());
        mvc.perform(get(MINE)).andExpect(status().isUnauthorized());
        mvc.perform(get(PLANS)).andExpect(status().isUnauthorized());
        mvc.perform(get(SEARCH + "/" + id)).andExpect(status().isNotFound());
    }

    @Test
    void aSuspendedCarOrOwnerDisappears() throws Exception {
        var id = draft(2, 3);
        publish(id).andExpect(status().isOk());
        decide("car-sharing/cars", car, "{\"decision\": \"SUSPEND\", \"message\": \"Complaint\"}").andExpect(status().isOk());
        find(2, 1).andExpect(jsonPath("$", empty()));
        mvc.perform(get(SEARCH + "/" + id)).andExpect(status().isNotFound());
        publish(draft(4, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_CAR_NOT_APPROVED"));
        decide("car-sharing/cars", car, "{\"decision\": \"RESTORE\"}").andExpect(status().isOk());
        decide("car-sharing/owners", companyId(owner), "{\"decision\": \"SUSPEND\", \"message\": \"Complaint\"}").andExpect(status().isOk());
        find(2, 1).andExpect(jsonPath("$", empty()));
        publish(draft(4, 3)).andExpect(jsonPath("$.code").value("CAR_TRIP_OWNER_NOT_APPROVED"));
    }

    @Test
    void aWeeklyTripWritesItsDaysAndFollowsChanges() throws Exception {
        var blocked = draft(4, 3);
        publish(blocked).andExpect(status().isOk());
        var id = plan("[1,2,3,4,5,6,7]", day(1), day(6));
        days(id).andExpect(jsonPath("$.days", hasSize(6))).andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(5)))
                .andExpect(jsonPath("$.days[3].problem").value("BUSY"));
        String skipped = JsonPath.read(days(id).andReturn().getResponse().getContentAsString(), "$.days[1].tripId");
        as(owner, post(MINE + "/" + skipped + "/unpublish")).andExpect(jsonPath("$.code").value("TRIP_IS_WEEKLY"));
        as(owner, post(MINE + "/" + skipped + "/cancel")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + blocked + "/cancel")).andExpect(status().isOk());

        as(owner, put(PLANS + "/" + id).content(planInput("[1,2,3,4,5,6,7]", day(1), day(5)).replace("4500", "4700"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.days", hasSize(5))).andExpect(jsonPath("$.days[1].status").value("CANCELLED"))
                .andExpect(jsonPath("$.days[?(@.status == 'PUBLISHED')]", hasSize(4)));
        find(4, 1).andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].seatPrice").value(4700));
        find(6, 1).andExpect(jsonPath("$", empty()));

        as(owner, post(PLANS + "/" + id + "/end")).andExpect(status().isNoContent());
        find(4, 1).andExpect(jsonPath("$", empty()));
        as(owner, get(PLANS)).andExpect(jsonPath("$", empty()));
        assertThat(jdbc.sql("SELECT count(*) FROM occupancies WHERE resource_id = ?::uuid").param(car).query(Integer.class).single()).isZero();
        as(owner, put(PLANS + "/" + id).content(planInput("[1]", day(1), null))).andExpect(status().isNotFound());
    }

    @Test
    void wrongWeeklyTripsAreRefused() throws Exception {
        for (var days : List.of("[]", "[8]", "[null]")) {
            as(owner, post(PLANS).content(planInput(days, day(1), null))).andExpect(status().isBadRequest());
        }
        as(owner, post(PLANS).content(planInput("[1]", day(5), day(4)))).andExpect(jsonPath("$.code").value("SERVICE_DATES_WRONG"));
        as(owner, post(PLANS).content(planInput("[1]", day(1), null).replace(car, UUID.randomUUID().toString()))).andExpect(status().isNotFound());
    }

    // ---- steps

    private void open(boolean open) throws Exception {
        as(admin, put("/api/v1/admin/car-sharing/opening").content("{\"open\": " + open + "}")).andExpect(status().isOk());
    }

    private String journey(int seats, int price) {
        return """
                {"fromId": "%s", "toId": "%s", "minutes": 450, "stops": [{"placeId": "%s", "pickup": true, "dropoff": true, "minutes": 270}], "vehicleId": "%s",
                 "seats": %d, "seatPrice": %d, "negotiable": true, "detourKm": 5, "bags": 1, "bagKg": 20, "wishes": ["NO_SMOKING"]}"""
                .formatted(place("Colombo"), place("Jaffna"), place("Vavuniya"), car, seats, price);
    }

    private ResultActions create(String journey, Instant departsAt) throws Exception {
        return as(owner, post(MINE).content("{\"journey\": %s, \"departsAt\": \"%s\"}".formatted(journey, departsAt)));
    }

    private String draft(int day, int seats) throws Exception {
        return JsonPath.read(create(journey(seats, 4500), at(day)).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "$[0].id");
    }

    private ResultActions publish(String id) throws Exception {
        return as(owner, post(MINE + "/" + id + "/publish"));
    }

    private ResultActions trip(String id) throws Exception {
        return as(owner, get(MINE + "/" + id));
    }

    private ResultActions choices(int day) throws Exception {
        return as(owner, get("/api/v1/car-sharing/owner/trip-choices").param("departsAt", at(day).toString()).param("arrivesAt", at(day).plusSeconds(27_000).toString()))
                .andExpect(status().isOk());
    }

    private String planInput(String weekdays, LocalDate from, LocalDate until) {
        return "{\"journey\": %s, \"weekdays\": %s, \"leaves\": \"07:00\", \"startsOn\": \"%s\"%s}"
                .formatted(journey(3, 4500), weekdays, from, until == null ? "" : ", \"endsOn\": \"" + until + "\"");
    }

    private String plan(String weekdays, LocalDate from, LocalDate until) throws Exception {
        return JsonPath.read(as(owner, post(PLANS).content(planInput(weekdays, from, until))).andExpect(status().isCreated()).andReturn().getResponse()
                .getContentAsString(), "$.id");
    }

    private ResultActions days(String plan) throws Exception {
        return as(owner, get(PLANS + "/" + plan)).andExpect(status().isOk());
    }

    /** Without a login. */
    private ResultActions find(int day, int people) throws Exception {
        return search("Colombo", "Jaffna", day, people);
    }

    private ResultActions search(String from, String to, int day, int people) throws Exception {
        return mvc.perform(get(SEARCH).param("from", place(from)).param("to", place(to)).param("date", day(day).toString()).param("passengers", "" + people));
    }

    private int occupancies(String trip) {
        return jdbc.sql("SELECT count(*) FROM occupancies WHERE trip_id = ?::uuid").param(trip).query(Integer.class).single();
    }

    private String driver() {
        return jdbc.sql("SELECT id::text FROM drivers WHERE user_id = ?").param(owner.id()).query(String.class).single();
    }

    private String place(String name) {
        return jdbc.sql("SELECT id::text FROM locations WHERE name_en = ? AND location_type = 'TOWN'").param(name).query(String.class).single();
    }

    private static LocalDate day(int fromToday) {
        return TODAY.plusDays(fromToday);
    }

    private static Instant at(int day) {
        return day(day).atTime(7, 0).atZone(ZoneId.of("Asia/Colombo")).toInstant();
    }
}
