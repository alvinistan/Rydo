package app.marketplace.bookings;

import app.marketplace.bookings.BookingDto.CancelInput;
import app.marketplace.bookings.BookingDto.DriverPassenger;
import app.marketplace.bookings.BookingDto.SeatInput;
import app.marketplace.bookings.BookingDto.TripPassenger;
import app.marketplace.bookings.BookingDto.VanInput;
import app.marketplace.bookings.BookingDto.View;
import app.marketplace.releases.PassengerSummary;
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

/** Passengers see their own bookings. A company sees who travels on its trips. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Bookings")
class BookingController {

    private final Bookings bookings;

    BookingController(Bookings bookings) {
        this.bookings = bookings;
    }

    @PostMapping("/bookings")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "bookSeats", summary = "Hold seats while the passenger pays. The same key gives the same booking")
    View book(@RequestHeader("Idempotency-Key") @Size(min = 8, max = 100) String key, @Valid @RequestBody SeatInput input) {
        return bookings.bookSeats(input, key);
    }

    @PostMapping("/bookings/full-van")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "bookVan", summary = "Hold a whole van at its fixed price while the passenger pays. The same key gives the same booking")
    View bookVan(@RequestHeader("Idempotency-Key") @Size(min = 8, max = 100) String key, @Valid @RequestBody VanInput input) {
        return bookings.bookVan(input, key);
    }

    @GetMapping("/bookings")
    @Operation(operationId = "listBookings", summary = "Own bookings, the newest first")
    List<View> list() {
        return bookings.list();
    }

    @GetMapping("/bookings/{id}")
    @Operation(operationId = "getBooking", summary = "One own booking")
    View get(@PathVariable UUID id) {
        return bookings.get(id);
    }

    @PostMapping("/bookings/{id}/cancel")
    @Operation(operationId = "cancelBooking", summary = "Give up a booking. A paid one is refunded by its terms")
    View cancel(@PathVariable UUID id, @Valid @RequestBody(required = false) CancelInput input) {
        return bookings.cancel(id, input == null ? null : input.refund());
    }

    @GetMapping("/trips/{id}/passengers")
    @Operation(operationId = "listTripPassengers", summary = "Passengers on a trip of the own company")
    List<TripPassenger> passengers(@PathVariable UUID id) {
        return bookings.passengers(id);
    }

    @GetMapping("/trips/{id}/passenger-summary")
    @Operation(operationId = "getTripPassengerSummary", summary = "How many women and men travel on a trip of the own company, and since when their details can be seen")
    PassengerSummary summary(@PathVariable UUID id) {
        return bookings.summary(id, false);
    }

    @GetMapping("/driver/trips/{id}/passenger-summary")
    @Operation(operationId = "getDriverPassengerSummary", summary = "How many women and men travel on an own trip of the driver, and since when their details can be seen")
    PassengerSummary driverSummary(@PathVariable UUID id) {
        return bookings.summary(id, true);
    }

    @GetMapping("/driver/trips/{id}/passengers")
    @Operation(operationId = "listDriverPassengers", summary = "Passengers on an own trip of the driver, without prices")
    List<DriverPassenger> driverPassengers(@PathVariable UUID id) {
        return bookings.passengersForDriver(id);
    }
}
