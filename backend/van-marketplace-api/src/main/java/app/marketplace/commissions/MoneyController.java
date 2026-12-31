package app.marketplace.commissions;

import app.marketplace.commissions.MoneyDto.Decision;
import app.marketplace.commissions.MoneyDto.Difference;
import app.marketplace.commissions.MoneyDto.OfTrip;
import app.marketplace.commissions.MoneyDto.Trail;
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

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin")
@Tag(name = "Money, admin")
class MoneyController {

    private final MoneyTrail trail;
    private final Differences differences;
    private final TripMoney trips;

    MoneyController(MoneyTrail trail, Differences differences, TripMoney trips) {
        this.trail = trail;
        this.differences = differences;
        this.trips = trips;
    }

    @GetMapping("/bookings/{reference}/money")
    @Operation(operationId = "getBookingMoney", summary = "Every step of the money of one booking, the oldest first")
    Trail get(@PathVariable String reference) {
        return trail.of(reference);
    }

    @GetMapping("/trips/{id}/money")
    @Operation(operationId = "getTripMoney", summary = "What each company and the platform get from a trip, also after passengers were moved")
    OfTrip ofTrip(@PathVariable UUID id) {
        return trips.of(id);
    }

    @GetMapping("/price-differences")
    @Operation(operationId = "listPriceDifferences", summary = "What was left after passengers were moved: the last 200 moved bookings")
    List<Difference> differences() {
        return differences.list();
    }

    @PostMapping("/price-differences/{bookingId}/decision")
    @Operation(operationId = "decidePriceDifference", summary = "Say who gets one difference, when the rules leave it to an admin")
    Difference decide(@PathVariable UUID bookingId, @Valid @RequestBody Decision input) {
        return differences.decide(bookingId, input);
    }
}
