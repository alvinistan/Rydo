package app.marketplace.privatehire;

import app.marketplace.privatehire.ChargeDto.DriverInput;
import app.marketplace.privatehire.ChargeDto.Input;
import app.marketplace.privatehire.ChargeDto.Settings;
import app.marketplace.privatehire.ChargeDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The company or its driver asks, the passenger decides. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Extra charges")
class ChargeController {

    private final Charges charges;

    ChargeController(Charges charges) {
        this.charges = charges;
    }

    @GetMapping("/trips/{id}/additional-charges/settings")
    @Operation(operationId = "getChargeSettings", summary = "Whether extra charges are switched on for an own trip, and their limits. For the company and the driver")
    Settings settings(@PathVariable UUID id) {
        return charges.settings(id);
    }

    @PostMapping("/additional-charges")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "askForCharge", summary = "Ask the group that hired the van of an own trip to approve an extra charge")
    View ask(@Valid @RequestBody Input input) {
        return charges.ask(input);
    }

    @GetMapping("/trips/{id}/additional-charges")
    @Operation(operationId = "listTripCharges", summary = "Extra charges of an own trip whose van is hired")
    List<View> ofTrip(@PathVariable UUID id) {
        return charges.ofTrip(id);
    }

    @GetMapping("/bookings/{id}/additional-charges")
    @Operation(operationId = "listBookingCharges", summary = "Extra charges of an own booking, the newest first")
    List<View> ofBooking(@PathVariable UUID id) {
        return charges.ofBooking(id);
    }

    @PostMapping("/additional-charges/{id}/approve")
    @Operation(operationId = "approveCharge", summary = "The passenger agrees to pay this")
    View approve(@PathVariable UUID id) {
        return charges.decide(id, true);
    }

    @PostMapping("/additional-charges/{id}/reject")
    @Operation(operationId = "rejectCharge", summary = "The passenger does not agree. The trip goes ahead")
    View reject(@PathVariable UUID id) {
        return charges.decide(id, false);
    }

    @PostMapping("/additional-charges/{id}/withdraw")
    @Operation(operationId = "withdrawCharge", summary = "The company takes back a charge that is not paid")
    View withdraw(@PathVariable UUID id) {
        return charges.withdraw(id);
    }

    @GetMapping("/driver/trips/{id}/additional-charges")
    @Operation(operationId = "listDriverCharges", summary = "Extra charges of an own trip of the driver, the newest first")
    List<View> ofDriver(@PathVariable UUID id) {
        return charges.ofDriver(id);
    }

    @PostMapping("/driver/trips/{id}/additional-charges")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "askForDriverCharge", summary = "The driver asks the group that hired the van for an extra charge, while the trip is on the road")
    View askAsDriver(@PathVariable UUID id, @Valid @RequestBody DriverInput input) {
        return charges.askAsDriver(id, input);
    }
}
