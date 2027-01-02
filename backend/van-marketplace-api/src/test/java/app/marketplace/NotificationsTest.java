package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.LocalTime;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.test.web.servlet.ResultActions;

/** What the apps tell a person, and when. */
class NotificationsTest extends TravelSteps {

    private static final Instant LATER = TODAY.plusDays(9).atTime(LocalTime.of(8, 0)).atZone(ZONE).toInstant();
    private static final String MINE = "/api/v1/notifications?audience=PASSENGER&language=";

    @Autowired
    TransactionTemplate transaction;

    @Autowired
    app.marketplace.bookings.Bookings bookings;

    private Person passenger;

    @BeforeEach
    void aPassenger() {
        passenger = person("PASSENGER");
    }

    @Test
    void aBookingIsToldToBothSidesInTheirLanguage() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(passenger, trip, false, 3);

        mine("en").andExpect(jsonPath("$", hasSize(1))).andExpect(jsonPath("$[0].code").value("BOOKED")).andExpect(jsonPath("$[0].title").value("Your seats are booked"))
                .andExpect(jsonPath("$[0].text").value(containsString("Colombo - Jaffna"))).andExpect(jsonPath("$[0].link").value("BOOKING"))
                .andExpect(jsonPath("$[0].linkId").value(id)).andExpect(jsonPath("$[0].read").value(false));
        mine("ta").andExpect(jsonPath("$[0].title").value("உங்கள் இருக்கைகள் முன்பதிவாகியுள்ளன"));
        mine("fr").andExpect(status().isBadRequest());
        as(owner, get("/api/v1/notifications?audience=COMPANY&audience=DRIVER&language=en")).andExpect(jsonPath("$[0].code").value("SEATS_BOOKED"))
                .andExpect(jsonPath("$[0].linkId").value(trip)).andExpect(jsonPath("$[1].code").value("CHECK_APPROVED"));
        assertThat(told(driverOf(trip), "DRIVER")).containsExactly("CHECK_APPROVED", "TRIP_GIVEN");
        as(owner, get(MINE + "en")).andExpect(jsonPath("$", hasSize(0)));
        mvc.perform(get(MINE + "en")).andExpect(status().isUnauthorized());
    }

    @Test
    void whatArrivesWhileThePersonReadsStaysNew() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        paid(passenger, trip, false, 3);
        unread().andExpect(jsonPath("$.count").value(1));
        var seen = read(mine("en"), "$[0].createdAt");
        paid(passenger, trip, false, 5);
        unread().andExpect(jsonPath("$.count").value(2));

        var body = "{\"audiences\": [\"PASSENGER\"], \"until\": \"%s\"}".formatted(seen);
        as(person("PASSENGER"), post("/api/v1/notifications/read").content(body)).andExpect(status().isNoContent());
        unread().andExpect(jsonPath("$.count").value(2));
        as(passenger, post("/api/v1/notifications/read").content(body)).andExpect(status().isNoContent());
        unread().andExpect(jsonPath("$.count").value(1));
        mine("en").andExpect(jsonPath("$[0].read").value(false)).andExpect(jsonPath("$[1].read").value(true));
    }

    @Test
    void theDayBeforeATripThePassengerIsRemindedOnce() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(passenger, trip, false, 3);
        remind();
        assertThat(told(passenger, "PASSENGER")).as("too early").containsExactly("BOOKED");
        leavesIn(id, 20 * 60);
        remind();
        assertThat(told(passenger, "PASSENGER")).as("just booked").containsExactly("BOOKED");
        jdbc.sql("UPDATE bookings SET confirmed_at = now() - interval '7 hours', created_at = now() - interval '7 hours' WHERE id = ?::uuid").param(id).update();
        remind();
        remind();
        assertThat(told(passenger, "PASSENGER")).containsExactly("BOOKED", "REMINDER");
        assertThat(SENT.get(passenger.phone())).contains("be at Colombo before");
    }

    @Test
    void anotherDriverAndTheStartAreToldToThePassengers() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(passenger, trip, false, 3);
        var other = approvedDriver(owner, person("PASSENGER"));
        as(owner, post("/api/v1/trips/" + trip + "/assignments/replace-driver").content("{\"driverId\": \"%s\", \"reason\": \"Ill\"}".formatted(other)))
                .andExpect(status().isOk());
        assertThat(told(passenger, "PASSENGER")).containsExactly("BOOKED", "DRIVER_CHANGED");
        assertThat(SENT.get(passenger.phone())).contains("the driver is now");

        leavesIn(id, -1);
        as(driverOf(trip), post("/api/v1/driver/trips/" + trip + "/start")).andExpect(status().isOk());
        assertThat(told(passenger, "PASSENGER")).containsExactly("BOOKED", "DRIVER_CHANGED", "TRIP_STARTED");
        assertThat(SENT.get(passenger.phone())).as("no text message for the start").contains("the driver is now");
    }

    @Test
    void aCancelledBookingIsToldToTheOtherSide() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var id = paid(passenger, trip, false, 3);
        as(passenger, post("/api/v1/bookings/" + id + "/cancel").content("{\"refund\": 4800}")).andExpect(status().isOk());
        assertThat(told(owner, "COMPANY")).endsWith("SEATS_BOOKED", "BOOKING_GIVEN_UP");
        assertThat(told(passenger, "PASSENGER")).containsExactly("BOOKED");
        run("Refunds.send");
        assertThat(told(passenger, "PASSENGER")).containsExactly("BOOKED", "REFUND_BACK");
    }

    @Test
    void aCompanySwitchesSomeNewsOffButNotTheImportantOnes() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        as(passenger, get("/api/v1/owner/alerts")).andExpect(jsonPath("$.code").value("NO_COMPANY"));
        as(owner, put("/api/v1/owner/alerts").content("{\"topics\": [\"SOMETHING\"]}")).andExpect(status().isBadRequest());
        as(owner, put("/api/v1/owner/alerts").content("{\"topics\": []}")).andExpect(jsonPath("$.topics", hasSize(0)));
        paid(passenger, trip, false, 3);
        leaves(trip, 20);
        run("FewBookingsCheck.tell");
        assertThat(told(owner, "COMPANY")).doesNotContain("SEATS_BOOKED", "FEW_BOOKINGS");
        decide("vehicles", jdbc.sql("SELECT vehicle_id::text FROM trips WHERE id = ?::uuid").param(trip).query(String.class).single(),
                "{\"decision\": \"SUSPEND\", \"message\": \"The seat belts are missing\"}").andExpect(status().isOk());
        assertThat(told(owner, "COMPANY")).contains("CHECK_SUSPENDED");
    }

    @Test
    void fewBookingsAreToldOnceTheDayBefore() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        paid(passenger, trip, false, 3);
        run("FewBookingsCheck.tell");
        assertThat(told(owner, "COMPANY")).as("too early").doesNotContain("FEW_BOOKINGS");
        leaves(trip, 20);
        run("FewBookingsCheck.tell");
        run("FewBookingsCheck.tell");
        assertThat(told(owner, "COMPANY")).filteredOn("FEW_BOOKINGS"::equals).hasSize(1);
        as(owner, get("/api/v1/notifications?audience=COMPANY&language=en")).andExpect(jsonPath("$[0].text").value(containsString(": 1 of ")))
                .andExpect(jsonPath("$[0].linkId").value(trip));
    }

    private void leaves(String trip, int hours) {
        leavesIn(jdbc.sql("SELECT id::text FROM bookings WHERE trip_id = ?::uuid LIMIT 1").param(trip).query(String.class).single(), hours * 60);
    }

    @Test
    void theCompanyHearsWhatTheAdminDecidedAndWhenAPaperEnds() throws Exception {
        approvedCompany(owner);
        var van = approvedVehicle(owner);
        decide("vehicles", van, "{\"decision\": \"SUSPEND\", \"message\": \"The seat belts are missing\"}").andExpect(status().isOk());
        as(owner, get("/api/v1/notifications?audience=COMPANY&language=en")).andExpect(jsonPath("$[0].code").value("CHECK_SUSPENDED"))
                .andExpect(jsonPath("$[0].title").value(containsString("suspended"))).andExpect(jsonPath("$[0].text").value("The seat belts are missing"))
                .andExpect(jsonPath("$[0].link").value("VEHICLE")).andExpect(jsonPath("$[0].linkId").value(van));
        decide("vehicles", van, "{\"decision\": \"RESTORE\"}").andExpect(status().isOk());

        ends(van, 20);
        run("VehiclePaperReminders.run");
        run("VehiclePaperReminders.run");
        assertThat(told(owner, "COMPANY")).filteredOn("PAPER_ENDING"::equals).hasSize(1);
        ends(van, 5);
        run("VehiclePaperReminders.run");
        run("DriverPaperReminders.run");
        assertThat(told(owner, "COMPANY")).filteredOn("PAPER_ENDING"::equals).hasSize(2);
    }

    @Test
    void oldMessagesGo() throws Exception {
        approvedCompany(owner);
        jdbc.sql("UPDATE notifications SET created_at = now() - interval '181 days' WHERE user_id = ?").param(owner.id()).update();
        run("Inbox.removeOld");
        assertThat(told(owner, "COMPANY")).isEmpty();
    }

    private void ends(String van, int days) {
        jdbc.sql("UPDATE vehicle_documents SET expires_on = ? WHERE vehicle_id = ?::uuid AND document_type = 'INSURANCE'").params(TODAY.plusDays(days), van).update();
    }

    /** At any time of the day. */
    private void remind() {
        transaction.executeWithoutResult(state -> ReflectionTestUtils.invokeMethod(bookings, "remindNow"));
    }

    private ResultActions mine(String language) throws Exception {
        return as(passenger, get(MINE + language));
    }

    private ResultActions unread() throws Exception {
        return as(passenger, get("/api/v1/notifications/unread?audience=PASSENGER"));
    }
}
