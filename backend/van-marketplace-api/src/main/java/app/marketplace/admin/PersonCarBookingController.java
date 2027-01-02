package app.marketplace.admin;

import app.marketplace.carsharing.CarBookingDesk;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.users.People;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Bookings of shared cars in Booking Management. They can be cancelled, but not moved or held. */
@RestController
@RequestMapping("/api/v1/admin/car-sharing/bookings/{reference}")
@Tag(name = "Booking management, admin")
class PersonCarBookingController {

    @Schema(name = "CarBookingAccount")
    record Passenger(@NotNull UUID id, String fullName, String phone, @Schema(description = "The last characters of the identity card number") String nicEnding) {}

    @Schema(name = "CarBookingBack", description = "What comes back when an admin cancels the booking now")
    record Back(
            @Schema(description = "False when the trip has left or the booking is over") @NotNull Boolean possible,
            @Schema(description = "What the passenger paid") @NotNull BigDecimal paid, @Schema(description = "Of what was paid") @NotNull BigDecimal percent,
            @NotNull BigDecimal refund) {}

    @Schema(name = "AdminCarCancellationInput")
    record CancelInput(
            @Schema(description = "How much comes back. Missing: as the terms of the booking say") BigDecimal percent,
            @Schema(description = "The refund that the admin was shown") @NotNull BigDecimal refund, @NotBlank @Size(max = 300) String reason) {}

    private final CarBookingDesk cars;
    private final People people;
    private final AuditRecorder audit;

    PersonCarBookingController(CarBookingDesk cars, People people, AuditRecorder audit) {
        this.cars = cars;
        this.people = people;
        this.audit = audit;
    }

    @GetMapping("/passenger")
    @Operation(operationId = "getPassengerOfCarBooking", summary = "Who booked. Looking is written to the audit log")
    @Transactional
    public Passenger passenger(@PathVariable String reference) {
        var booking = find(reference);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "BOOKING_OPENED", "CAR_BOOKING", booking.id(), null, Map.of()));
        var person = people.find(booking.passengerUserId()).orElseThrow();
        return new Passenger(person.id(), person.fullName(), person.phone(), person.nicEnding());
    }

    @GetMapping("/refund")
    @Operation(operationId = "getCarBookingBack", summary = "What comes back now, by the terms of the booking or with another percentage")
    Back refund(@PathVariable String reference, @RequestParam(required = false) BigDecimal percent) {
        var booking = find(reference);
        var open = booking.status().equals("CONFIRMED") || booking.status().equals("PENDING_PAYMENT");
        return (open ? cars.refundNow(booking.id(), percent) : java.util.Optional.<CarBookingDesk.Back>empty())
                .map(back -> new Back(true, booking.paid(), back.percent(), back.refund()))
                .orElseGet(() -> new Back(false, booking.paid(), BigDecimal.ZERO, BigDecimal.ZERO));
    }

    @PostMapping("/cancel")
    @Operation(operationId = "cancelCarBookingByTeam", summary = "Cancel the booking of a passenger and send back what the admin was shown")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void cancel(@PathVariable String reference, @Valid @RequestBody CancelInput input) {
        cars.cancel(find(reference).id(), input.percent(), input.refund(), input.reason().strip());
    }

    private CarBookingDesk.Booking find(String reference) {
        return cars.find(reference).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
    }
}
