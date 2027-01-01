package app.marketplace.payments;

import app.marketplace.payments.CashDto.Agreement;
import app.marketplace.payments.CashDto.Correction;
import app.marketplace.payments.CashDto.Input;
import app.marketplace.payments.CashDto.Missing;
import app.marketplace.payments.CashDto.Trip;
import app.marketplace.payments.CashDto.View;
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

@RestController
@RequestMapping("/api/v1")
@Tag(name = "Cash")
class CashController {

    private final Cash cash;

    CashController(Cash cash) {
        this.cash = cash;
    }

    @PostMapping("/bookings/{id}/cash")
    @Operation(operationId = "payDriver", summary = "Confirm an own booking that is paid to the driver, where an admin allows it")
    View agree(@PathVariable UUID id, @Valid @RequestBody Agreement input) {
        return cash.agree(id, input.transferNotice());
    }

    @GetMapping("/bookings/{id}/cash")
    @Operation(operationId = "getBookingCash", summary = "What is due for an own booking in cash, and the receipts")
    View own(@PathVariable UUID id) {
        return cash.own(id);
    }

    @GetMapping("/driver/trips/{id}/cash")
    @Operation(operationId = "getDriverTripCash", summary = "Cash to collect on an own trip of the driver")
    Trip driver(@PathVariable UUID id) {
        return cash.ofTrip(id, true);
    }

    @PostMapping("/driver/trips/{id}/cash")
    @Operation(operationId = "collectDriverCash", summary = "The driver took cash from a passenger")
    Trip driver(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return cash.collect(id, true, input);
    }

    @GetMapping("/trips/{id}/cash")
    @Operation(operationId = "getTripCash", summary = "Cash of a trip of the own company, and who has it")
    Trip company(@PathVariable UUID id) {
        return cash.ofTrip(id, false);
    }

    @PostMapping("/trips/{id}/cash")
    @Operation(operationId = "collectTripCash", summary = "The company records cash that its driver took")
    Trip company(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return cash.collect(id, false, input);
    }

    @PostMapping("/trips/{id}/cash/corrections")
    @Operation(operationId = "correctTripCash", summary = "The company takes back a wrong record of cash, until it is in a payout")
    Trip correct(@PathVariable UUID id, @Valid @RequestBody Correction input) {
        return cash.correct(id, input);
    }

    @GetMapping("/admin/cash")
    @Operation(operationId = "listMissingCash", summary = "Cash of finished trips that nobody has recorded")
    List<Missing> missing() {
        return cash.missing();
    }
}
