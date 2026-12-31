package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.test.web.servlet.ResultActions;

/** The lists of the team, and what it can do about a trip. */
class CarDeskTest extends CarBookingSteps {

    private static final String DESK = "/api/v1/admin/car-sharing/";

    private String number;

    @BeforeEach
    void theNumberOfTheTrip() {
        number = jdbc.sql("SELECT reference FROM cs_trips WHERE id = ?::uuid").param(trip).query(String.class).single();
        jdbc.sql("UPDATE users SET full_name = 'Meena Ravi' WHERE phone = ?").param(passenger.phone()).update();
    }

    @Test
    void theListsAreOnlyForAdmins() throws Exception {
        for (var path : List.of("trips?period=PLANNED", "bookings?period=PLANNED", "bookings/CS-1", "offers")) {
            as(passenger, get(DESK + path)).andExpect(status().isForbidden());
        }
        as(owner, post(DESK + "trips/" + trip + "/hide").content(because("Mine"))).andExpect(status().isForbidden());
    }

    @Test
    void aHiddenTripCannotBeBookedUntilItIsShownAgain() throws Exception {
        paid(passenger, 1);
        decide("hide", "Wrong price").andExpect(status().isOk()).andExpect(jsonPath("$.withdrawnReason").value("Wrong price")).andExpect(jsonPath("$.bookedSeats").value(1));
        decide("hide", "Twice").andExpect(status().isConflict());

        var other = person("PASSENGER");
        book(other, key(), 2).andExpect(jsonPath("$.code").value("TRIP_NOT_ON_SALE"));
        as(other, get("/api/v1/car-sharing/trips/" + trip)).andExpect(status().isNotFound());
        assertThatThrownBy(() -> jdbc.sql("""
                INSERT INTO cs_bookings (reference, trip_id, passenger_id, seat_count, seat_price, fare_amount, passenger_fee, pickup_stop_id, dropoff_stop_id,
                  commission_rule_id, cancellation_rule_id, hold_expires_at)
                SELECT 'X', trip_id, ?, 1, seat_price, seat_price, passenger_fee, pickup_stop_id, dropoff_stop_id, commission_rule_id, cancellation_rule_id, now()
                FROM cs_bookings WHERE trip_id = ?::uuid
                """).params(other.id(), trip).update()).isInstanceOf(DataAccessException.class).hasMessageContaining("cannot book this trip");
        as(owner, get("/api/v1/car-sharing/owner/trips/" + trip)).andExpect(jsonPath("$.withdrawnReason").value("Wrong price")).andExpect(jsonPath("$.status").value("PUBLISHED"));
        assertThat(told(owner)).contains("OWN_CAR_TRIP_OFF_SALE");

        decide("show", null).andExpect(jsonPath("$.withdrawnReason").doesNotExist());
        held(other, 2);
        assertThat(told(owner)).contains("OWN_CAR_TRIP_ON_SALE");
    }

    @Test
    void aTripThatTheTeamCancelsGivesEverythingBackAndDoesNotCountAgainstTheOwner() throws Exception {
        var booking = paid(passenger, 1);
        decide("cancel", "The car was in an accident").andExpect(jsonPath("$.status").value("CANCELLED")).andExpect(jsonPath("$.withdrawnReason").value("The car was in an accident"));
        booking(passenger, booking).andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(told(passenger)).contains("CAR_TRIP_CANCELLED_BY_US").doesNotContain("CAR_TRIP_CANCELLED");
        assertThat(told(owner)).contains("OWN_CAR_TRIP_CANCELLED");
        assertThat(jdbc.sql("SELECT let_down FROM cs_trips WHERE id = ?::uuid").param(trip).query(Boolean.class).single()).isFalse();
        decide("cancel", "Again").andExpect(status().isConflict());
        decide("show", null).andExpect(status().isConflict());

        as(admin, get(DESK + "bookings/" + reference(booking)))
                .andExpect(jsonPath("$.steps[*].what").value(org.hamcrest.Matchers.contains(
                        "SEATS_HELD", "PAID", "COMMISSION", "EARNING", "CANCELLED", "MONEY_BACK", "COMMISSION_BACK", "EARNING_BACK")))
                .andExpect(jsonPath("$.steps[4].who").value("TEAM"))
                .andExpect(jsonPath("$.steps[5].amount").value(4500.0))
                .andExpect(jsonPath("$.money.paid").value(0.0))
                .andExpect(jsonPath("$.money.ownerGets").value(0.0));
    }

    @Test
    void theRecordShowsTheNegotiationAndTheMoney() throws Exception {
        var offer = id(as(passenger, post("/api/v1/car-sharing/trips/" + trip + "/offers").content("{\"seats\": 1, \"seatPrice\": 4000}")).andExpect(status().isCreated()));
        as(admin, get(DESK + "offers?open=true")).andExpect(jsonPath("$[?(@.id == '" + offer + "')].status").value("SENT"))
                .andExpect(jsonPath("$[?(@.id == '" + offer + "')].askedPrice").value(4500.0));
        as(owner, post("/api/v1/car-sharing/owner/offers/" + offer + "/counter").content("{\"seatPrice\": 4200}")).andExpect(status().isOk());
        as(passenger, post("/api/v1/car-sharing/offers/" + offer + "/accept").content("{\"seatPrice\": 4200}")).andExpect(status().isOk());
        var booking = id(send(passenger, key(), input(4200, 1).replaceFirst("\\{", "{\"offerId\": \"" + offer + "\", ")).andExpect(status().isCreated()));
        finish(passenger, pay(passenger, booking), true).andExpect(jsonPath("$.status").value("SUCCESS"));

        as(admin, get(DESK + "bookings/" + reference(booking).toLowerCase()))
                .andExpect(jsonPath("$.booking.passenger").value("Meena Ravi"))
                .andExpect(jsonPath("$.tripReference").value(number))
                .andExpect(jsonPath("$.commissionPercent").value(10))
                .andExpect(jsonPath("$.steps[*].what").value(org.hamcrest.Matchers.contains(
                        "PRICE_OFFERED", "PRICE_COUNTERED", "PRICE_ACCEPTED", "SEATS_HELD", "PAID", "COMMISSION", "EARNING")))
                .andExpect(jsonPath("$.steps[0].name").value("Meena Ravi"))
                .andExpect(jsonPath("$.steps[1].who").value("OWNER"))
                .andExpect(jsonPath("$.steps[1].amount").value(4200.0))
                .andExpect(jsonPath("$.money.commission").value(420.0))
                .andExpect(jsonPath("$.money.ownerGets").value(3780.0))
                .andExpect(jsonPath("$.payout").doesNotExist());
        as(admin, get(DESK + "offers?open=true")).andExpect(jsonPath("$[?(@.id == '" + offer + "')]").isEmpty());
        as(admin, get(DESK + "offers")).andExpect(jsonPath("$[?(@.id == '" + offer + "')].booking").value(reference(booking)));
        as(admin, get(DESK + "bookings/CS-NONE")).andExpect(status().isNotFound());
    }

    @Test
    void theListsFindATripAndItsBookings() throws Exception {
        var booking = paid(passenger, 1, 2);
        find("trips", "PLANNED", number).andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].seats").value(3)).andExpect(jsonPath("$[0].bookedSeats").value(2));
        find("bookings", "PLANNED", reference(booking)).andExpect(jsonPath("$[0].total").value(9000.0)).andExpect(jsonPath("$[0].seats").value(2));
        find("trips", "PLANNED", "%").andExpect(jsonPath("$").isEmpty());
        find("trips", "ENDED", number).andExpect(jsonPath("$").isEmpty());
        departs("-1 hour");
        find("trips", "PLANNED", number).andExpect(jsonPath("$").isEmpty());
        find("trips", "UNDERWAY", number).andExpect(jsonPath("$[0].status").value("PUBLISHED"));
        find("bookings", "UNDERWAY", reference(booking)).andExpect(jsonPath("$[0].status").value("CONFIRMED"));
        decide("cancel", "Nobody came").andExpect(status().isOk());
        find("trips", "ENDED", number).andExpect(jsonPath("$[0].status").value("CANCELLED"));
    }

    // ---- steps

    private ResultActions find(String list, String period, String text) throws Exception {
        return as(admin, get(DESK + list).param("period", period).param("text", text)).andExpect(status().isOk());
    }

    private ResultActions decide(String what, String reason) throws Exception {
        return as(admin, post(DESK + "trips/" + trip + "/" + what).content(because(reason)));
    }

    private static String because(String reason) {
        return "{\"reason\": \"%s\"}".formatted(reason);
    }

    private String reference(String booking) {
        return jdbc.sql("SELECT reference FROM cs_bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }

    private List<String> told(Person person) {
        return jdbc.sql("SELECT code FROM notifications WHERE user_id = ?").param(person.id()).query(String.class).list();
    }
}
