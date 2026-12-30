package app.marketplace.commissions;

import app.marketplace.commissions.MoneyDto.Trail;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/bookings")
@Tag(name = "Money, admin")
class MoneyController {

    private final MoneyTrail trail;

    MoneyController(MoneyTrail trail) {
        this.trail = trail;
    }

    @GetMapping("/{reference}/money")
    @Operation(operationId = "getBookingMoney", summary = "Every step of the money of one booking, the oldest first")
    Trail get(@PathVariable String reference) {
        return trail.of(reference);
    }
}
