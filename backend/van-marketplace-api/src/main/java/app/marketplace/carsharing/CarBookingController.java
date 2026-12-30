package app.marketplace.carsharing;

import app.marketplace.carsharing.CarBookingDto.Input;
import app.marketplace.carsharing.CarBookingDto.TripPassenger;
import app.marketplace.carsharing.CarBookingDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Passengers see their own bookings. The owner of the car sees who travels. */
@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing, bookings")
class CarBookingController {

    private final CarBookings bookings;

    CarBookingController(CarBookings bookings) {
        this.bookings = bookings;
    }

    @PostMapping("/bookings")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "bookCarSeats", summary = "Hold seats in a shared car while the passenger pays. The same key gives the same booking")
    View book(@RequestHeader("Idempotency-Key") @Size(min = 8, max = 100) String key, @Valid @RequestBody Input input) {
        return bookings.book(input, key);
    }

    @GetMapping("/bookings")
    @Operation(operationId = "listCarBookings", summary = "Own bookings of shared cars, the newest first")
    List<View> list() {
        return bookings.list();
    }

    @GetMapping("/bookings/{id}")
    @Operation(operationId = "getCarBooking", summary = "One own booking of a shared car, with its ticket")
    View get(@PathVariable UUID id) {
        return bookings.get(id);
    }

    @PostMapping("/bookings/{id}/cancel")
    @Operation(operationId = "cancelCarBooking", summary = "Give up seats that are not paid yet")
    View cancel(@PathVariable UUID id) {
        return bookings.cancel(id);
    }

    @GetMapping("/owner/trips/{id}/passengers")
    @Operation(operationId = "listCarTripPassengers", summary = "Who has paid for a seat on my trip")
    List<TripPassenger> passengers(@PathVariable UUID id) {
        return bookings.passengers(id);
    }
}
