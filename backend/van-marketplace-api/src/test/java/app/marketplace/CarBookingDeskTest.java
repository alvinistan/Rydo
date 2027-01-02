package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.carsharing.CarBookingDesk;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.AuthorityUtils;
import org.springframework.security.core.context.SecurityContextHolder;

/** What the page for managing all bookings uses for shared cars. */
class CarBookingDeskTest extends CarBookingSteps {

    @Autowired
    CarBookingDesk desk;

    private UUID adminId;

    @BeforeEach
    void anAdmin() {
        adminId = userId(admin);
    }

    @AfterEach
    void logOut() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void theTeamSeesAllBookingsOfAPassengerAndWhatHappened() throws Exception {
        var paid = UUID.fromString(paid(passenger, 1, 2));
        var held = UUID.fromString(held(passenger, 3));
        var list = desk.ofPassenger(userId(passenger));
        assertThat(list).extracting(CarBookingDesk.Booking::id).containsExactly(held, paid);
        assertThat(list.getFirst().paid()).isZero();
        var booking = desk.find(paid).orElseThrow();
        assertThat(booking.status()).isEqualTo("CONFIRMED");
        assertThat(booking.seats()).hasSize(2);
        assertThat(booking.paid()).isEqualByComparingTo("9000");
        assertThat(booking.refunded()).isZero();
        assertThat(desk.history(paid)).extracting(CarBookingDesk.Entry::what).contains("SEATS_HELD", "PAID", "COMMISSION", "EARNING");
        assertThat(desk.ofPassenger(adminId)).isEmpty();
        assertThat(desk.find(UUID.randomUUID())).isEmpty();
        assertThat(desk.history(UUID.randomUUID())).isEmpty();
    }

    @Test
    void theTeamCancelsOneBookingWithItsOwnPercent() throws Exception {
        var id = UUID.fromString(paid(passenger, 1, 2));
        var other = paid(person("PASSENGER"), 3);
        var quarter = BigDecimal.valueOf(25);
        assertThat(desk.refundNow(id, quarter).orElseThrow().refund()).isEqualByComparingTo("2250");
        for (var wrong : List.of(-1, 101)) {
            assertThatThrownBy(() -> desk.refundNow(id, BigDecimal.valueOf(wrong))).hasMessageContaining("between 0 and 100");
        }
        login();
        assertThatThrownBy(() -> desk.cancel(id, quarter, new BigDecimal("2250"), " ")).hasMessageContaining("Say why");
        assertThatThrownBy(() -> desk.cancel(id, quarter, new BigDecimal("9000"), "Asked by phone")).hasMessageContaining("2250");
        desk.cancel(id, quarter, new BigDecimal("2250"), "Asked by phone");

        var after = desk.find(id).orElseThrow();
        assertThat(after.status()).isEqualTo("CANCELLED");
        assertThat(after.paid()).isEqualByComparingTo("9000");
        assertThat(after.refunded()).isEqualByComparingTo("2250");
        assertThat(desk.history(id)).anySatisfy(entry -> {
            assertThat(entry.what()).isEqualTo("CANCELLED");
            assertThat(entry.who()).isEqualTo("TEAM");
        });
        assertThat(desk.refundNow(id, null)).isEmpty();
        assertThatThrownBy(() -> desk.cancel(id, null, BigDecimal.ZERO, "Again")).hasMessageContaining("already ended");
        assertThat(jdbc.sql("SELECT r.reason FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.cs_booking_id = ?").param(id).query(String.class).single())
                .isEqualTo("TEAM_CANCELLED");
        assertThat(jdbc.sql("SELECT actor_id::text || ' ' || (after_state->>'reason') FROM audit_logs WHERE entity_type = 'CAR_BOOKING' AND entity_id = ?").param(id)
                .query(String.class).single()).isEqualTo(adminId + " Asked by phone");
        assertThat(jdbc.sql("SELECT code FROM notifications WHERE user_id IN (?, ?) AND code LIKE '%CAR_BOOKING_CANCELLED%'").params(userId(passenger), userId(owner))
                .query(String.class).list()).containsExactlyInAnyOrder("CAR_BOOKING_CANCELLED_BY_US", "OWN_CAR_BOOKING_CANCELLED");
        assertThat(desk.find(UUID.fromString(other)).orElseThrow().status()).isEqualTo("CONFIRMED");
    }

    @Test
    void theTermsOfTheBookingCountWithoutAnOwnPercent() throws Exception {
        var id = UUID.fromString(paid(passenger, 1));
        var back = desk.refundNow(id, null).orElseThrow();
        booking(passenger, id.toString()).andExpect(jsonPath("$.cancellation.refund").value(back.refund().doubleValue()));
        login();
        desk.cancel(id, null, back.refund(), "Ill");
        var held = UUID.fromString(held(passenger, 1));
        login();
        desk.cancel(held, null, null, "Ill");
        assertThat(desk.find(held).orElseThrow().status()).isEqualTo("CANCELLED");

        var late = UUID.fromString(paid(passenger, 2));
        departs("-1 minute");
        assertThat(desk.refundNow(late, null)).isEmpty();
        login();
        assertThatThrownBy(() -> desk.cancel(late, null, BigDecimal.ZERO, "Late")).hasMessageContaining("already left");
    }

    @Test
    void anAdminFindsAndCancelsItInBookingManagement() throws Exception {
        var id = UUID.fromString(paid(passenger, 1, 2));
        var reference = desk.find(id).orElseThrow().reference();
        var root = "/api/v1/admin/car-sharing/bookings/" + reference;
        as(admin, get("/api/v1/admin/people/" + userId(passenger) + "/bookings")).andExpect(jsonPath("$.bookings[0].service").value("CAR_SHARING"))
                .andExpect(jsonPath("$.bookings[0].reference").value(reference)).andExpect(jsonPath("$.bookings[0].people").value(2))
                .andExpect(jsonPath("$.bookings[0].current").value(true));
        as(admin, get(root + "/passenger")).andExpect(jsonPath("$.phone").value(passenger.phone()));
        as(passenger, get(root + "/passenger")).andExpect(status().isForbidden());
        as(admin, get(root + "/refund?percent=25")).andExpect(jsonPath("$.possible").value(true)).andExpect(jsonPath("$.paid").value(9000))
                .andExpect(jsonPath("$.refund").value(2250));
        as(admin, post(root + "/cancel").content("{\"percent\": 25, \"refund\": 9000, \"reason\": \"Asked by phone\"}")).andExpect(jsonPath("$.code").value("REFUND_CHANGED"));
        as(admin, post(root + "/cancel").content("{\"percent\": 25, \"refund\": 2250, \"reason\": \"Asked by phone\"}")).andExpect(status().isNoContent());
        assertThat(desk.find(id).orElseThrow().refunded()).isEqualByComparingTo("2250");
        as(admin, get(root + "/refund")).andExpect(jsonPath("$.possible").value(false));
        assertThat(jdbc.sql("SELECT action FROM audit_logs WHERE entity_id = ? AND actor_id = ? ORDER BY id").params(id, adminId).query(String.class).list())
                .containsExactly("BOOKING_OPENED", "CANCEL");
    }

    private void login() {
        SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(adminId.toString(), null, AuthorityUtils.createAuthorityList("ROLE_ADMIN")));
    }

    private UUID userId(Person person) {
        return jdbc.sql("SELECT id FROM users WHERE phone = ?").param(person.phone()).query(UUID.class).single();
    }
}
