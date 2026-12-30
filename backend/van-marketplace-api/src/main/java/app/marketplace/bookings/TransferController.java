package app.marketplace.bookings;

import app.marketplace.bookings.TransferDto.MoveInput;
import app.marketplace.bookings.TransferDto.OtherTrip;
import app.marketplace.bookings.TransferDto.OtherTripInput;
import app.marketplace.bookings.TransferDto.Plan;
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

/** Moving passengers to another trip, for companies and admins, and the answers of the passengers. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Moving passengers")
class TransferController {

    private final Transfers transfers;

    TransferController(Transfers transfers) {
        this.transfers = transfers;
    }

    @GetMapping("/trips/{id}/transfers")
    @Operation(operationId = "getMovePlan", summary = "Where the passengers of an own trip could travel instead, and who was moved")
    Plan plan(@PathVariable UUID id) {
        return transfers.ofCompany(id);
    }

    @PostMapping("/trips/{id}/transfers")
    @Operation(operationId = "movePassengers", summary = "Move all passengers of an own trip to another trip")
    Plan move(@PathVariable UUID id, @Valid @RequestBody MoveInput input) {
        return transfers.moveByCompany(id, input.toTripId());
    }

    @GetMapping("/admin/transfers")
    @Operation(operationId = "listMoveSuggestions", summary = "Trips with few passengers who could travel on another trip")
    List<Plan> suggestions() {
        return transfers.suggestions();
    }

    @GetMapping("/admin/trips/{id}/transfers")
    @Operation(operationId = "getMovePlanForAdmin", summary = "The same as for the company, with the money")
    Plan adminPlan(@PathVariable UUID id) {
        return transfers.ofAdmin(id);
    }

    @PostMapping("/admin/trips/{id}/transfers")
    @Operation(operationId = "movePassengersForAdmin", summary = "Move all passengers of a trip to another trip")
    Plan adminMove(@PathVariable UUID id, @Valid @RequestBody MoveInput input) {
        return transfers.moveByAdmin(id, input.toTripId());
    }

    @GetMapping("/bookings/{id}/move/trips")
    @Operation(operationId = "listOtherTrips", summary = "Trips that a moved passenger can take instead, at the price already paid")
    List<OtherTrip> others(@PathVariable UUID id) {
        return transfers.others(id);
    }

    @PostMapping("/bookings/{id}/move/accept")
    @Operation(operationId = "acceptMove", summary = "Travel on the new trip")
    BookingDto.View accept(@PathVariable UUID id) {
        return transfers.accept(id);
    }

    @PostMapping("/bookings/{id}/move/other-trip")
    @Operation(operationId = "takeOtherTrip", summary = "Travel on another trip instead")
    BookingDto.View other(@PathVariable UUID id, @Valid @RequestBody OtherTripInput input) {
        return transfers.takeOther(id, input.tripId());
    }

    @PostMapping("/bookings/{id}/move/refuse")
    @Operation(operationId = "refuseMove", summary = "Do not travel, and get the money back")
    BookingDto.View refuse(@PathVariable UUID id) {
        return transfers.refuse(id);
    }
}
