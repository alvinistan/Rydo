package app.marketplace.tickets;

import app.marketplace.tickets.TicketDto.Answer;
import app.marketplace.tickets.TicketDto.Boarding;
import app.marketplace.tickets.TicketDto.Input;
import app.marketplace.tickets.TicketDto.MissedInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Tag(name = "Tickets")
class TicketController {

    private final Tickets tickets;

    TicketController(Tickets tickets) {
        this.tickets = tickets;
    }

    @GetMapping("/api/v1/bookings/{id}/tickets")
    @Operation(operationId = "listTickets", summary = "The tickets of an own booking")
    List<TicketDto.View> list(@PathVariable UUID id) {
        return tickets.of(id);
    }

    @GetMapping("/api/v1/driver/trips/{id}/boarding")
    @Operation(operationId = "getDriverBoarding", summary = "Who is on board of an own trip of the driver")
    Boarding boarding(@PathVariable UUID id) {
        return tickets.boarding(id, true);
    }

    @PostMapping("/api/v1/driver/trips/{id}/boarding")
    @Operation(operationId = "boardTicket", summary = "Check a ticket at the door. A good one boards once, and every check is kept")
    Answer board(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return tickets.board(id, input);
    }

    @DeleteMapping("/api/v1/driver/trips/{id}/boarding/{ticket}")
    @Operation(operationId = "undoBoarding", summary = "Take back a boarding by mistake, until the trip ends")
    Boarding undo(@PathVariable UUID id, @PathVariable String ticket) {
        return tickets.undo(id, ticket);
    }

    @PostMapping("/api/v1/driver/trips/{id}/missed")
    @Operation(operationId = "markDriverMissed", summary = "Nobody of this booking came. A ticket that is scanned later takes it back")
    Boarding missed(@PathVariable UUID id, @Valid @RequestBody MissedInput input) {
        return tickets.missed(id, input.booking(), true);
    }

    @GetMapping("/api/v1/trips/{id}/boarding")
    @Operation(operationId = "getTripBoarding", summary = "Who is on board of a trip of the own company")
    Boarding ofCompany(@PathVariable UUID id) {
        return tickets.boarding(id, false);
    }

    @PostMapping("/api/v1/trips/{id}/missed")
    @Operation(operationId = "markTripMissed", summary = "Nobody of this booking came. After the trip only for a passenger who wanted to pay the driver")
    Boarding missedByCompany(@PathVariable UUID id, @Valid @RequestBody MissedInput input) {
        return tickets.missed(id, input.booking(), false);
    }
}
