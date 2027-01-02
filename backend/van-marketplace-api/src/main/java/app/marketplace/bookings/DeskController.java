package app.marketplace.bookings;

import app.marketplace.bookings.ChangeDto.AdminCancelInput;
import app.marketplace.bookings.ChangeDto.AdminInput;
import app.marketplace.bookings.ChangeDto.Hold;
import app.marketplace.bookings.ChangeDto.ReasonInput;
import app.marketplace.bookings.ChangeDto.Trips;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.users.People;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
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

/** Booking Management for admins. Everything that is opened or changed here is in the audit log with the name of the admin. */
@RestController
@RequestMapping("/api/v1/admin")
@Tag(name = "Booking management, admin")
class DeskController {

    @Schema(name = "DeskPassenger", description = "The account that made the booking")
    record Passenger(
            @NotNull UUID id, String fullName, String phone,
            @Schema(description = "The last characters of the identity card number. Missing when the passenger gave none") String nicEnding) {}

    @Schema(name = "DeskBooking")
    record Desk(@NotNull BookingDto.View booking, @NotNull Passenger passenger) {}

    @Schema(name = "DeskTicketHold")
    record DeskHold(
            @NotNull Hold hold, @NotNull Passenger passenger, @Schema(description = "What goes back when the token is paid out by the refund policy") @NotNull BigDecimal refund) {}

    private final Bookings bookings;
    private final TicketChanges tickets;
    private final Changes changes;
    private final People people;
    private final AuditRecorder audit;

    DeskController(Bookings bookings, TicketChanges tickets, Changes changes, People people, AuditRecorder audit) {
        this.bookings = bookings;
        this.tickets = tickets;
        this.changes = changes;
        this.people = people;
        this.audit = audit;
    }

    @GetMapping("/bookings/{reference}")
    @Operation(operationId = "openBooking", summary = "One van booking with its passenger. Opening it is written to the audit log")
    @Transactional
    public Desk open(@PathVariable String reference) {
        var id = bookings.idOf(reference);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "BOOKING_OPENED", "BOOKING", id, null, Map.of()));
        return new Desk(bookings.view(id), passenger(bookings.passengerOf(id)));
    }

    @GetMapping("/bookings/{reference}/change/trips")
    @Operation(operationId = "listDeskTrips", summary = "Trips that the seats of a booking can move to")
    Trips trips(@PathVariable String reference, @RequestParam(required = false) LocalDate date) {
        return tickets.tripsFor(bookings.idOf(reference), date);
    }

    @PostMapping("/bookings/{reference}/change")
    @Operation(operationId = "moveBooking", summary = "Move the seats of a passenger to another trip. If it costs more, they move when the passenger has paid the rest")
    BookingDto.View move(@PathVariable String reference, @Valid @RequestBody AdminInput input) {
        return tickets.move(bookings.idOf(reference), input.tripId(), input.price(), input.reason().strip());
    }

    @PostMapping("/bookings/{reference}/hold")
    @Operation(operationId = "holdBooking", summary = "Hold the ticket of a passenger. The passenger gets the token")
    Hold hold(@PathVariable String reference, @Valid @RequestBody ReasonInput input) {
        return tickets.hold(bookings.idOf(reference), input.reason().strip());
    }

    @PostMapping("/bookings/{reference}/cancel")
    @Operation(operationId = "cancelBookingByTeam", summary = "Cancel the booking of a passenger and send back what the refund policy says, or another amount")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void cancel(@PathVariable String reference, @Valid @RequestBody AdminCancelInput input) {
        bookings.cancelByTeam(bookings.idOf(reference), input.byPolicy(), input.refund(), input.reason().strip());
    }

    // ---- held tickets

    @GetMapping("/ticket-holds")
    @Operation(operationId = "listAllTicketHolds", summary = "Held tickets of all passengers, those that wait first")
    @Transactional(readOnly = true)
    public List<DeskHold> holds() {
        var found = changes.newest(300);
        var views = changes.views(found);
        return java.util.stream.IntStream.range(0, found.size()).mapToObj(i -> deskHold(found.get(i), views.get(i))).toList();
    }

    @GetMapping("/ticket-holds/{token}/trips")
    @Operation(operationId = "listDeskTokenTrips", summary = "Trips that a held ticket can be used for")
    Trips tokenTrips(@PathVariable String token, @RequestParam(required = false) LocalDate date) {
        return tickets.tripsForToken(token, date, true);
    }

    @PostMapping("/ticket-holds/{token}/use")
    @Operation(operationId = "useTicketHoldByTeam", summary = "Book another trip for a passenger with the held ticket")
    BookingDto.View use(@PathVariable String token, @Valid @RequestBody AdminInput input) {
        return tickets.use(token, input.tripId(), input.price(), input.reason().strip());
    }

    @PostMapping("/ticket-holds/{token}/refund")
    @Operation(operationId = "refundTicketHold", summary = "Pay out a token that was not used, also after its time")
    Hold refund(@PathVariable String token, @Valid @RequestBody AdminCancelInput input) {
        return tickets.refund(token, input.byPolicy(), input.refund(), input.reason().strip());
    }

    private DeskHold deskHold(Changes.Ticket ticket, Hold view) {
        return new DeskHold(view, passenger(ticket.passengerId()), TicketChanges.byPolicy(ticket));
    }

    private Passenger passenger(UUID id) {
        var person = people.find(id).orElseThrow();
        return new Passenger(person.id(), person.fullName(), person.phone(), person.nicEnding());
    }
}
