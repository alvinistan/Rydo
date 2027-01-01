package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

/** The list of bookings of a company says what the passenger agreed to pay and what the company earns with it. */
class CompanyBookingsTest extends TravelSteps {

    private static final String BOOKINGS = "/api/v1/owner/bookings";
    private static final Instant LATER = Instant.now().truncatedTo(ChronoUnit.MINUTES).plus(6, ChronoUnit.DAYS);

    @Test
    void theMoneyFollowsAMovedPassenger() throws Exception {
        var priya = person("PASSENGER");
        var from = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var jana = person("PASSENGER");
        var to = trip(jana, LATER.plusSeconds(600), 4000, true, "Colombo", "Jaffna");
        hold(person("PASSENGER"), from, false, 5);
        list(owner).andExpect(jsonPath("$.bookings", hasSize(0)));
        var moved = reference(paid(priya, from, false, 3, 4));
        list(owner).andExpect(jsonPath("$.bookings[0].reference").doesNotExist()).andExpect(jsonPath("$.bookings[0].passenger").doesNotExist());
        release("VAN", from).andExpect(status().isOk());
        list(owner).andExpect(jsonPath("$.bookings", hasSize(1))).andExpect(jsonPath("$.bookings[0].reference").value(moved))
                .andExpect(jsonPath("$.bookings[0].passenger").value("Test Passenger")).andExpect(jsonPath("$.bookings[0].people").value(2)).andExpect(jsonPath("$.bookings[0].fullVan").value(false))
                .andExpect(jsonPath("$.bookings[0].from.nameEn").value("Colombo")).andExpect(jsonPath("$.bookings[0].fare").value(9600.0))
                .andExpect(jsonPath("$.bookings[0].commission").value(960.0)).andExpect(jsonPath("$.bookings[0].earns").value(8640.0))
                .andExpect(jsonPath("$.bookings[0].state").value("CONFIRMED")).andExpect(jsonPath("$.next").doesNotExist());
        list(jana).andExpect(jsonPath("$.bookings", hasSize(0)));

        as(owner, post("/api/v1/trips/" + from + "/transfers").content("{\"toTripId\": \"%s\"}".formatted(to))).andExpect(status().isOk());
        list(owner).andExpect(jsonPath("$.bookings[0].state").value("MOVED_AWAY")).andExpect(jsonPath("$.bookings[0].passenger").doesNotExist()).andExpect(jsonPath("$.bookings[0].tripId").value(from))
                .andExpect(jsonPath("$.bookings[0].earns").value(0.0));
        // The release belongs to the first trip, and not to the one that they join.
        list(jana).andExpect(jsonPath("$.bookings[0].state").value("CONFIRMED")).andExpect(jsonPath("$.bookings[0].passenger").doesNotExist()).andExpect(jsonPath("$.bookings[0].tripId").value(to))
                .andExpect(jsonPath("$.bookings[0].commission").value(0.0)).andExpect(jsonPath("$.bookings[0].earns").value(8000.0));
    }

    @Test
    void cancelledBookingsStayAndOlderOnesFollow() throws Exception {
        var trip = trip(owner, LATER, 4800, true, "Colombo", "Jaffna");
        var priya = person("PASSENGER");
        var first = paid(priya, trip, false, 1);
        var second = reference(paid(person("PASSENGER"), trip, false, 2));
        as(priya, post("/api/v1/bookings/" + first + "/cancel").content("{\"refund\": 4800}")).andExpect(status().isOk());
        release("VAN", trip).andExpect(status().isOk());
        list(owner).andExpect(jsonPath("$.bookings[*].state").value(org.hamcrest.Matchers.contains("CONFIRMED", "CANCELLED")))
                .andExpect(jsonPath("$.bookings[1].fare").value(4800.0)).andExpect(jsonPath("$.bookings[1].commission").value(0.0))
                .andExpect(jsonPath("$.bookings[1].earns").value(0.0));
        var line = jdbc.sql("SELECT min(c.line_no) FROM commissions c JOIN bookings b ON b.id = c.booking_id WHERE b.reference = ?").param(second).query(Long.class).single();
        as(owner, get(BOOKINGS + "?before=" + line)).andExpect(jsonPath("$.bookings", hasSize(1))).andExpect(jsonPath("$.bookings[0].reference").value(reference(first)));
        assertThat(as(person("PASSENGER"), get(BOOKINGS)).andReturn().getResponse().getStatus()).isIn(403, 404);
    }

    private ResultActions list(Person person) throws Exception {
        return as(person, get(BOOKINGS)).andExpect(status().isOk());
    }

    private String reference(String booking) {
        return jdbc.sql("SELECT reference FROM bookings WHERE id = ?::uuid").param(booking).query(String.class).single();
    }
}
