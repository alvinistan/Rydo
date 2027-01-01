package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** The layout of a van, the seats that are for sale on one trip, and that nobody can buy any other seat. */
class SeatChoiceTest extends TravelSteps {

    private static final Instant MORNING = TODAY.plusDays(12).atTime(LocalTime.of(9, 0)).atZone(ZONE).toInstant();

    private String van;
    private String driver;

    @BeforeEach
    void aVanWithTenSeats() throws Exception {
        approvedCompany(owner);
        van = approvedVehicle(owner);
        driver = approvedDriver(owner, person("PASSENGER"));
        // Seats as in the drawing of the owner: one beside the driver and three rows of three.
        jdbc.sql("UPDATE vehicles SET verified_passenger_seats = 10, declared_passenger_seats = 10 WHERE id = ?::uuid").param(van).update();
        template("STANDARD").andExpect(status().isOk());
    }

    // ---- the layout of the van

    @Test
    void thereAreLayoutsToStartFrom() throws Exception {
        as(owner, get("/api/v1/vehicles/seat-templates?seats=10")).andExpect(jsonPath("$[*].template", contains("STANDARD", "BUS", "NO_SEATS")))
                .andExpect(jsonPath("$[0].seats", hasSize(10))).andExpect(jsonPath("$[0].seats[?(@.kind == 'NORMAL')]", hasSize(10)))
                .andExpect(jsonPath("$[0].seats[?(@.row == 1)].column", contains(1)))
                .andExpect(jsonPath("$[1].seats", hasSize(10))).andExpect(jsonPath("$[1].seats[?(@.kind == 'NORMAL')]", hasSize(7)))
                .andExpect(jsonPath("$[1].seats[?(@.kind == 'CLOSED')].label", contains("8", "9", "10")))
                .andExpect(jsonPath("$[2].seats", hasSize(1)));
        for (int seats = 1; seats <= 60; seats++) {
            as(owner, get("/api/v1/vehicles/seat-templates?seats=" + seats)).andExpect(jsonPath("$[0].seats", hasSize(seats)))
                    .andExpect(jsonPath("$[0].seats[0].row").value(1)).andExpect(jsonPath("$[0].seats[?(@.row == 1 && @.column == 4)]", hasSize(0)));
        }
        as(owner, get("/api/v1/vehicles/seat-templates?seats=61")).andExpect(status().isBadRequest());
    }

    @Test
    void theOwnerChoosesALayoutAndEveryVersionIsKept() throws Exception {
        template("BUS").andExpect(jsonPath("$.seatTemplate").value("BUS")).andExpect(jsonPath("$.seats[?(@.kind == 'CLOSED')].label", contains("8", "9", "10")));
        layout("7").andExpect(jsonPath("$.seatTemplate").value("CUSTOM"));
        layout("1,2,3,4,5,6,7,8,9,10").andExpect(jsonPath("$.code").value("NO_SEATS_OPEN"));
        as(admin, get("/api/v1/admin/vehicles/" + van)).andExpect(jsonPath("$.layouts[0].template").value("CUSTOM")).andExpect(jsonPath("$.layouts[1].template").value("BUS"))
                .andExpect(jsonPath("$.layouts[1].seats", hasSize(10))).andExpect(jsonPath("$.layouts[0].by").exists());
        assertThat(jdbc.sql("""
                SELECT before_state ->> 'notForSale' || ' > ' || (after_state ->> 'notForSale') FROM audit_logs
                WHERE entity_id = ?::uuid AND action = 'CHANGE_LAYOUT' ORDER BY id DESC LIMIT 1""").param(van).query(String.class).single()).isEqualTo("8, 9, 10 > 7");
    }

    @Test
    void aVanWithoutSeatsIsOnlyHiredAsAWhole() throws Exception {
        template("NO_SEATS").andExpect(jsonPath("$.seats", hasSize(1)));
        as(owner, get("/api/v1/trips/vans?departsAt=%s&arrivesAt=%s".formatted(MORNING, MORNING.plusSeconds(3600)))).andExpect(jsonPath("$[0].wholeOnly").value(true));
        as(owner, post("/api/v1/trips").content(trip("FLEXIBLE", 0, null))).andExpect(jsonPath("$.code").value("NO_SEATS"));
        as(owner, post("/api/v1/trips").content(trip("PRIVATE_ONLY", 0, null))).andExpect(status().isCreated());
    }

    // ---- the seats of a trip

    @Test
    void everyTripHasItsOwnSeatsAndTheVanKeepsIts() throws Exception {
        var all = draft(0, null);
        var six = draft(1, "[\"1\", \"8\", \"9\", \"10\"]");
        var four = draft(2, "[\"2\", \"3\", \"4\", \"5\", \"6\", \"7\"]");
        for (var id : List.of(all, six, four)) {
            publish(id).andExpect(status().isOk());
        }
        open(all, 10);
        open(six, 6).andExpect(jsonPath("$.seats[?(@.state == 'BLOCKED')].label", contains("1", "8", "9", "10"))).andExpect(jsonPath("$.seats", hasSize(10)));
        open(four, 4);
        as(owner, get("/api/v1/trips/" + six)).andExpect(jsonPath("$.totalSeats").value(10)).andExpect(jsonPath("$.seats").value(6))
                .andExpect(jsonPath("$.ownSeats").value(true)).andExpect(jsonPath("$.closedSeats", hasSize(4)));
        as(owner, get("/api/v1/vehicles/" + van)).andExpect(jsonPath("$.seatTemplate").value("STANDARD"));
        mvc.perform(get("/api/v1/trips/search?from=%s&to=%s&date=%s&passengers=7".formatted(place("Colombo"), place("Jaffna"), TODAY.plusDays(13))))
                .andExpect(jsonPath("$[?(@.id == '%s')]".formatted(six), hasSize(0)));
    }

    @Test
    void aTripFollowsTheVanUntilItsSeatsAreChosen() throws Exception {
        var follows = draft(0, null);
        var own = draft(1, "[\"2\"]");
        template("BUS");
        publish(follows).andExpect(jsonPath("$.seats").value(7)).andExpect(jsonPath("$.ownSeats").value(false));
        publish(own).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("SEATS_CHANGED"));
        choose(own, "2").andExpect(jsonPath("$.seats").value(9));
        publish(own).andExpect(jsonPath("$.seats").value(9));
        template("STANDARD");
        open(follows, 7);
    }

    @Test
    void wrongSeatsAreRefused() throws Exception {
        as(owner, post("/api/v1/trips").content(trip("SEAT_ONLY", 0, "[\"11\"]"))).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        as(owner, post("/api/v1/trips").content(trip("SEAT_ONLY", 0, "[\"}\"]"))).andExpect(jsonPath("$.code").value("SEATS_WRONG"));
        var id = draft(0, null);
        choose(id, "1,2,3,4,5,6,7,8,9,10").andExpect(jsonPath("$.code").value("NO_SEATS_OPEN"));
        var other = person("PASSENGER");
        approvedCompany(other);
        as(other, put("/api/v1/trips/" + id + "/seats").content("{\"closedSeats\": []}")).andExpect(status().isNotFound());
        as(other, get("/api/v1/trips/" + id + "/seats")).andExpect(status().isNotFound());
        as(owner, get("/api/v1/admin/trips/" + id + "/seats")).andExpect(status().isForbidden());
    }

    // ---- booking

    @Test
    void nobodyBooksASeatThatIsNotForSale() throws Exception {
        var id = onSale(0, "[\"8\", \"9\", \"10\"]");
        var passenger = person("PASSENGER");
        book(passenger, id, 8).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("SEAT_TAKEN"));
        book(passenger, id, 7, 8).andExpect(status().isConflict());
        open(id, 7);
        assertThatThrownBy(() -> jdbc.sql("""
                UPDATE trip_seats SET state = 'BOOKED', booking_id = gen_random_uuid() WHERE trip_id = ?::uuid AND seat_no = 8""").param(id).update())
                .hasMessageContaining("not for sale");
    }

    @Test
    void aSeatWithAPassengerStaysAndTheOthersCanChange() throws Exception {
        var id = onSale(0, null);
        var passenger = person("PASSENGER");
        paid(passenger, id, false, 3);
        var held = hold(passenger, id, false, 4);
        choose(id, "3").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("SEAT_IN_USE"));
        choose(id, "2,4").andExpect(jsonPath("$.code").value("SEAT_IN_USE"));
        as(owner, get("/api/v1/trips/" + id + "/seats")).andExpect(jsonPath("$.notForSale").value(0)).andExpect(jsonPath("$.booked").value(1))
                .andExpect(jsonPath("$.held").value(1)).andExpect(jsonPath("$.free").value(8)).andExpect(jsonPath("$.canChange").value(true));
        choose(id, "9,10").andExpect(jsonPath("$.totalSeats").value(10)).andExpect(jsonPath("$.seats").value(8)).andExpect(jsonPath("$.notForSale").value(2))
                .andExpect(jsonPath("$.booked").value(1)).andExpect(jsonPath("$.held").value(1)).andExpect(jsonPath("$.free").value(6));
        book(passenger, id, 9).andExpect(status().isConflict());
        choose(id, "10").andExpect(jsonPath("$.seats").value(9));
        book(passenger, id, 9).andExpect(status().isCreated());

        // Once its time to pay is over, the seat can go off sale, and a late payment does not get it back.
        jdbc.sql("UPDATE seat_holds SET expires_at = now() - interval '1 second' WHERE booking_id = ?::uuid").param(held).update();
        choose(id, "4,10").andExpect(status().isOk());
        assertThat(booked(id)).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("UPDATE trip_seats SET state = 'BLOCKED', booking_id = NULL WHERE trip_id = ?::uuid AND seat_no = 3").param(id).update())
                .hasMessageContaining("has a passenger");

        as(admin, get("/api/v1/admin/trips/" + id + "/seats")).andExpect(jsonPath("$.changes", hasSize(3)))
                .andExpect(jsonPath("$.changes[0].before", contains("10"))).andExpect(jsonPath("$.changes[0].after", contains("4", "10")))
                .andExpect(jsonPath("$.changes[0].onSale").value(true)).andExpect(jsonPath("$.trip.booked").value(1)).andExpect(jsonPath("$.trip.notForSale").value(2));
        as(admin, get("/api/v1/admin/trips?day=" + TODAY.plusDays(12))).andExpect(jsonPath("$[?(@.id == '%s')].seats".formatted(id), contains(8)));
    }

    @Test
    void aGroupThatPaysForTheWholeVanKeepsIt() throws Exception {
        var id = onSale(0, "[\"10\"]");
        var group = person("PASSENGER");
        as(group, post("/api/v1/bookings/full-van").header("Idempotency-Key", UUID.randomUUID().toString()).content("""
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "passengers": 10, "fullName": "Test Group", "phone": "+94775550142"}"""
                .formatted(id, stop(id, true), stop(id, false)))).andExpect(status().is4xxClientError());
        var booking = read(as(group, post("/api/v1/bookings/full-van").header("Idempotency-Key", UUID.randomUUID().toString()).content("""
                {"tripId": "%s", "pickupStopId": "%s", "dropoffStopId": "%s", "passengers": 9, "fullName": "Test Group", "phone": "+94775550142"}"""
                .formatted(id, stop(id, true), stop(id, false)))).andExpect(status().isCreated()), "$.id");
        choose(id, "").andExpect(jsonPath("$.code").value("SEAT_IN_USE"));
        pay(group, booking);
        assertThat(booked(id)).isEqualTo(9);
        assertThat(jdbc.sql("SELECT seats FROM trip_passenger_counts WHERE trip_id = ?::uuid").param(id).query(Integer.class).single()).isEqualTo(9);
        choose(id, "").andExpect(jsonPath("$.code").value("SEATS_FIXED"));
    }

    @Test
    void closingAndBookingOneSeatAtTheSameMomentCannotBothWork() throws Exception {
        var id = onSale(0, null);
        for (int seat = 1; seat <= 5; seat++) {
            int no = seat;
            var closedNow = jdbc.sql("SELECT coalesce(string_agg(label, ','), '') FROM trip_seats WHERE trip_id = ?::uuid AND state = 'BLOCKED'").param(id)
                    .query(String.class).single();
            var passenger = person("PASSENGER");
            List<Callable<Integer>> calls = List.of(
                    () -> book(passenger, id, no).andReturn().getResponse().getStatus(),
                    () -> choose(id, closedNow.isEmpty() ? "" + no : closedNow + "," + no).andReturn().getResponse().getStatus());
            var answers = together(calls);
            assertThat(answers).as("seat " + no).containsAnyOf(201, 200).contains(409);
        }
    }

    // ---- money

    @Test
    void commissionComesFromPaidSeatsOnly() throws Exception {
        var id = onSale(0, "[\"1\", \"8\", \"9\", \"10\"]");
        for (int seat = 2; seat <= 5; seat++) {
            paid(person("PASSENGER"), id, false, seat);
        }
        hold(person("PASSENGER"), id, false, 6);
        as(admin, get("/api/v1/admin/trips/" + id + "/money")).andExpect(jsonPath("$.customers").value(8000)).andExpect(jsonPath("$.commission").value(800));
        as(owner, get("/api/v1/trips/" + id + "/seats")).andExpect(jsonPath("$.seats").value(6)).andExpect(jsonPath("$.booked").value(4))
                .andExpect(jsonPath("$.free").value(1)).andExpect(jsonPath("$.notForSale").value(4));
    }

    // ----

    private ResultActions template(String template) throws Exception {
        var vehicle = as(owner, get("/api/v1/vehicles/" + van)).andReturn();
        return as(owner, put("/api/v1/vehicles/" + van).content("""
                {"variantId": "%s", "registrationNumber": "%s", "manufactureYear": %s, "passengerSeats": 10, "airConditioned": true, "features": {}, "seatTemplate": "%s"}"""
                .formatted(path(vehicle, "$.variantId"), path(vehicle, "$.registrationNumber"), path(vehicle, "$.manufactureYear"), template)));
    }

    private static Object path(org.springframework.test.web.servlet.MvcResult answer, String path) throws Exception {
        return com.jayway.jsonpath.JsonPath.read(answer.getResponse().getContentAsString(), path);
    }

    /** The standard layout with these seats closed. */
    private ResultActions layout(String closed) throws Exception {
        var off = List.of(closed.split(","));
        List<Integer> columns = List.of(1, 2, 4);
        var seats = new StringBuilder("{\"row\": 1, \"column\": 1, \"kind\": \"%s\"}".formatted(off.contains("1") ? "CLOSED" : "NORMAL"));
        for (int i = 2; i <= 10; i++) {
            seats.append(", {\"row\": %d, \"column\": %d, \"kind\": \"%s\"}".formatted((i - 2) / 3 + 2, columns.get((i - 2) % 3), off.contains("" + i) ? "CLOSED" : "NORMAL"));
        }
        return as(owner, put("/api/v1/vehicles/" + van + "/seat-layout").content("{\"seats\": [" + seats + "]}"));
    }

    private String trip(String mode, int days, String closed) {
        var departs = MORNING.plusSeconds(days * 86400L);
        return """
                {"fromId": "%s", "toId": "%s", "departsAt": "%s", "arrivesAt": "%s", "stops": [], "vehicleId": "%s", "mode": "%s",
                 "seatPrice": 2000, "wholeVehiclePrice": 65000, "acceptsTransfers": true, "closedSeats": %s}"""
                .formatted(place("Colombo"), place("Jaffna"), departs, departs.plusSeconds(8 * 3600), van, mode, closed);
    }

    private String draft(int days, String closed) throws Exception {
        return read(as(owner, post("/api/v1/trips").content(trip("FLEXIBLE", days, closed))).andExpect(status().isCreated()), "$.id");
    }

    private ResultActions publish(String id) throws Exception {
        return as(owner, post("/api/v1/trips/" + id + "/publish").content("{\"driverId\": \"%s\"}".formatted(driver)));
    }

    private String onSale(int days, String closed) throws Exception {
        var id = draft(days, closed);
        publish(id).andExpect(status().isOk());
        return id;
    }

    private ResultActions choose(String id, String closed) throws Exception {
        return as(owner, put("/api/v1/trips/" + id + "/seats").content("{\"closedSeats\": [%s]}".formatted(closed.isEmpty() ? "" : "\"" + closed.replace(",", "\",\"") + "\"")));
    }

    private ResultActions open(String id, int seats) throws Exception {
        return mvc.perform(get("/api/v1/trips/" + id + "/offer")).andExpect(jsonPath("$.offer.seats").value(seats)).andExpect(jsonPath("$.offer.freeSeats").value(seats));
    }

    private ResultActions book(Person passenger, String id, Integer... seats) throws Exception {
        return as(passenger, post("/api/v1/bookings").header("Idempotency-Key", UUID.randomUUID().toString()).content(body(id, false, seats)));
    }
}
