package app.marketplace.tickets;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;

final class TicketDto {

    private TicketDto() {}

    @Schema(name = "TicketStatus")
    enum Status { ISSUED, BOARDED, CANCELLED, EXPIRED }

    @Schema(name = "Ticket")
    record View(
            @NotNull String reference, @Schema(description = "Empty for a ticket for the whole van") Integer seatNo, @Schema(description = "The text of the QR code") @NotNull String qr,
            @NotNull Status status) {}
}
