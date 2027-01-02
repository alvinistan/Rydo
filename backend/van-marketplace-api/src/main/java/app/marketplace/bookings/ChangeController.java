package app.marketplace.bookings;

import app.marketplace.bookings.ChangeDto.Hold;
import app.marketplace.bookings.ChangeDto.Input;
import app.marketplace.bookings.ChangeDto.Trips;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Passengers move their own seats to another date, or hold the ticket and use its token later. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Moving and holding tickets")
class ChangeController {

    private final TicketChanges tickets;
    private final Bookings bookings;

    ChangeController(TicketChanges tickets, Bookings bookings) {
        this.tickets = tickets;
        this.bookings = bookings;
    }

    @GetMapping("/bookings/{id}/change/trips")
    @Operation(operationId = "listChangeTrips", summary = "Trips on the same route with enough free seats, on one day or on the next dates")
    Trips trips(@PathVariable UUID id, @RequestParam(required = false) LocalDate date) {
        bookings.tripOfOwn(id);
        return tickets.tripsFor(id, date);
    }

    @PostMapping("/bookings/{id}/change")
    @Operation(operationId = "changeBooking", summary = "Move the own seats to another trip. Gives the new booking, which waits for the payment when it costs more")
    BookingDto.View change(@PathVariable UUID id, @Valid @RequestBody Input input) {
        bookings.tripOfOwn(id);
        return tickets.move(id, input.tripId(), input.price(), null);
    }

    @PostMapping("/bookings/{id}/hold")
    @Operation(operationId = "holdTicket", summary = "Give the seats back and get a token for another date")
    Hold hold(@PathVariable UUID id) {
        bookings.tripOfOwn(id);
        return tickets.hold(id, null);
    }

    @GetMapping("/ticket-holds")
    @Operation(operationId = "listTicketHolds", summary = "Own held tickets, the newest first")
    List<Hold> holds() {
        return tickets.own();
    }

    @GetMapping("/ticket-holds/{token}/trips")
    @Operation(operationId = "listTokenTrips", summary = "Trips that a held ticket can be used for")
    Trips tokenTrips(@PathVariable String token, @RequestParam(required = false) LocalDate date) {
        return tickets.tripsForToken(token, date, false);
    }

    @PostMapping("/ticket-holds/{token}/use")
    @Operation(operationId = "useTicketHold", summary = "Book another trip with a held ticket. The new booking waits for the payment when it costs more")
    BookingDto.View use(@PathVariable String token, @Valid @RequestBody Input input) {
        return tickets.use(token, input.tripId(), input.price(), null);
    }
}
