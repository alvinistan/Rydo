package app.marketplace.refunds;

import app.marketplace.refunds.RefundDto.AdminView;
import app.marketplace.refunds.RefundDto.ArrivalInput;
import app.marketplace.refunds.RefundDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Passengers see their own refunds. The paths below /admin are only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Refunds")
class RefundController {

    private final Refunds refunds;

    RefundController(Refunds refunds) {
        this.refunds = refunds;
    }

    @GetMapping("/bookings/{id}/refunds")
    @Operation(operationId = "listBookingRefunds", summary = "Money that comes back from an own booking")
    List<View> ofBooking(@PathVariable UUID id) {
        return refunds.ofBooking(id);
    }

    @GetMapping("/car-sharing/bookings/{id}/refunds")
    @Operation(operationId = "listCarBookingRefunds", summary = "Money that comes back from an own booking of a shared car")
    List<View> ofCarBooking(@PathVariable UUID id) {
        return refunds.ofCarBooking(id);
    }

    @GetMapping("/admin/refunds")
    @Operation(operationId = "listRefunds", summary = "Refunds, those that need an admin first")
    List<AdminView> list() {
        return refunds.list();
    }

    @GetMapping("/admin/bookings/{reference}/refunds")
    @Operation(operationId = "listRefundsOfBooking", summary = "Every refund of a booking of a van or a shared car")
    List<AdminView> ofReference(@PathVariable String reference) {
        return refunds.ofReference(reference);
    }

    @PostMapping("/admin/refunds/{id}/approve")
    @Operation(operationId = "approveRefund", summary = "Approve a refund that the terms do not decide, or send one again")
    AdminView approve(@PathVariable UUID id) {
        return refunds.approve(id);
    }

    @PostMapping("/admin/refunds/{id}/arrived")
    @Operation(operationId = "confirmRefund", summary = "The bank or the payment company confirmed that the money is back")
    AdminView arrived(@PathVariable UUID id, @Valid @RequestBody ArrivalInput input) {
        return refunds.arrived(id, input.reference());
    }
}
