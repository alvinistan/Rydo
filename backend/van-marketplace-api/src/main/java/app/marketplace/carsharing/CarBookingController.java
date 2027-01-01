package app.marketplace.carsharing;

import app.marketplace.carsharing.CarBookingDto.CancelInput;
import app.marketplace.carsharing.CarBookingDto.Input;
import app.marketplace.carsharing.CarBookingDto.TicketInput;
import app.marketplace.carsharing.CarBookingDto.TripPassenger;
import app.marketplace.carsharing.CarBookingDto.View;
import app.marketplace.carsharing.CarMoneyDto.Earnings;
import app.marketplace.releases.PassengerSummary;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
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
    private final CarMoney money;

    CarBookingController(CarBookings bookings, CarMoney money) {
        this.bookings = bookings;
        this.money = money;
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
    @Operation(operationId = "cancelCarBooking", summary = "Give up seats. A paid booking is refunded by its terms")
    View cancel(@PathVariable UUID id, @Valid @RequestBody(required = false) CancelInput input) {
        return bookings.cancel(id, input == null ? null : input.refund());
    }

    @GetMapping("/owner/trips/{id}/passenger-summary")
    @Operation(operationId = "getCarPassengerSummary", summary = "How many women and men travel on my trip, and since when I can see their details")
    PassengerSummary summary(@PathVariable UUID id) {
        return bookings.summary(id);
    }

    @GetMapping("/owner/trips/{id}/passengers")
    @Operation(operationId = "listCarTripPassengers", summary = "Who has paid for a seat on my trip")
    List<TripPassenger> passengers(@PathVariable UUID id) {
        return bookings.passengers(id);
    }

    @PostMapping("/owner/trips/{id}/tickets")
    @Operation(operationId = "checkCarTicket", summary = "Check a scanned ticket. Answers with its passengers, who have got on. From one hour before departure")
    List<TripPassenger> checkTicket(@PathVariable UUID id, @Valid @RequestBody TicketInput input) {
        return bookings.checkTicket(id, input.code());
    }

    @PostMapping("/owner/trips/{id}/bookings/{booking}/board")
    @Operation(operationId = "boardCarPassengers", summary = "The passengers of this booking have got on, without scanning their ticket")
    List<TripPassenger> board(@PathVariable UUID id, @PathVariable UUID booking) {
        return bookings.board(id, booking);
    }

    @DeleteMapping("/owner/trips/{id}/bookings/{booking}/board")
    @Operation(operationId = "unboardCarPassengers", summary = "Take back a boarding by mistake")
    List<TripPassenger> unboard(@PathVariable UUID id, @PathVariable UUID booking) {
        return bookings.unboard(id, booking);
    }

    @GetMapping("/owner/earnings")
    @Operation(operationId = "getCarEarnings", summary = "What my shared trips bring me after the commission")
    Earnings earnings() {
        return money.earnings();
    }
}
