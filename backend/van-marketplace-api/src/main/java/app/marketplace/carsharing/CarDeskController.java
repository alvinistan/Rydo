package app.marketplace.carsharing;

import app.marketplace.carsharing.CarDeskDto.BookingRow;
import app.marketplace.carsharing.CarDeskDto.OfferRow;
import app.marketplace.carsharing.CarDeskDto.Period;
import app.marketplace.carsharing.CarDeskDto.Trail;
import app.marketplace.carsharing.CarDeskDto.TripRow;
import app.marketplace.carsharing.CarDeskDto.WithdrawInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/car-sharing")
@Tag(name = "Car Sharing for the team")
class CarDeskController {

    private final CarDesk desk;
    private final CarTrips trips;

    CarDeskController(CarDesk desk, CarTrips trips) {
        this.desk = desk;
        this.trips = trips;
    }

    @GetMapping("/trips")
    @Operation(operationId = "listCarTrips", summary = "Published trips. The text is a part of the trip number, the owner's name or the number plate")
    List<TripRow> trips(@RequestParam Period period, @RequestParam(defaultValue = "") @Size(max = 100) String text) {
        return desk.trips(period, text);
    }

    @PostMapping("/trips/{id}/hide")
    @Operation(operationId = "hideCarTrip", summary = "Stop new bookings and price offers. Passengers who have booked keep their seats")
    TripRow hide(@PathVariable UUID id, @Valid @RequestBody WithdrawInput input) {
        trips.hide(id, input.reason().strip());
        return desk.trip(id);
    }

    @PostMapping("/trips/{id}/show")
    @Operation(operationId = "showCarTrip", summary = "Put a hidden trip on sale again")
    TripRow show(@PathVariable UUID id) {
        trips.show(id);
        return desk.trip(id);
    }

    @PostMapping("/trips/{id}/cancel")
    @Operation(operationId = "cancelCarTripAsAdmin", summary = "Cancel a trip before it starts. Everybody gets everything back")
    TripRow cancel(@PathVariable UUID id, @Valid @RequestBody WithdrawInput input) {
        trips.stop(id, input.reason().strip());
        return desk.trip(id);
    }

    @GetMapping("/bookings")
    @Operation(operationId = "listCarBookingsAsAdmin", summary = "Bookings by the time of their trip. The text is a part of the booking number or a name")
    List<BookingRow> bookings(@RequestParam Period period, @RequestParam(defaultValue = "") @Size(max = 100) String text) {
        return desk.bookings(period, text);
    }

    @GetMapping("/bookings/{reference}")
    @Operation(operationId = "getCarBookingRecord", summary = "Every step of a booking and its money, the oldest first")
    Trail trail(@PathVariable String reference) {
        return desk.trail(reference);
    }

    @GetMapping("/offers")
    @Operation(operationId = "listCarOffersAsAdmin", summary = "Price offers, the newest first")
    List<OfferRow> offers(@RequestParam(defaultValue = "false") boolean open) {
        return desk.offers(open);
    }
}
