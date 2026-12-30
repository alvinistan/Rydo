package app.marketplace.tickets;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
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
}
