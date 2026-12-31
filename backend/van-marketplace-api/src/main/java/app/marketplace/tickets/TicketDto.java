package app.marketplace.tickets;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;

final class TicketDto {

    private TicketDto() {}

    @Schema(name = "TicketStatus")
    enum Status { ISSUED, BOARDED, CANCELLED, EXPIRED }

    @Schema(name = "Ticket")
    record View(
            @NotNull String reference, @Schema(description = "Empty for a ticket for the whole van") Integer seatNo, @Schema(description = "The text of the QR code") @NotNull String qr,
            @NotNull Status status) {}

    @Schema(name = "BoardingMethod", description = "The camera, the number typed in, or a tap in the list")
    enum Method { SCAN, NUMBER, LIST }

    @Schema(name = "BoardingResult")
    enum Result { BOARDED, ALREADY_BOARDED, WRONG_TRIP, CANCELLED, UNKNOWN, UNDONE }

    @Schema(name = "BoardingSeat")
    record Seat(
            @NotNull String ticket, @NotNull String booking, @Schema(description = "Empty for a whole van") String seat, @Schema(description = "Empty until this ticket boards") Instant boardedAt,
            @Schema(description = "The driver or the company recorded that nobody came") @NotNull Boolean missed, @Schema(description = "The passenger pays the driver") @NotNull Boolean cash) {}

    @Schema(name = "Boarding")
    record Boarding(@Schema(description = "Whether passengers can board now") @NotNull Boolean open, @NotNull List<Seat> seats) {}

    @Schema(name = "BoardingInput")
    record Input(@Schema(description = "The text of the QR code, or the number of the ticket") @NotBlank @Size(max = 200) String ticket, @NotNull Method method) {}

    @Schema(name = "BoardingAnswer")
    record Answer(@NotNull Result result, @Schema(description = "Only for a ticket of this trip") Seat seat, @NotNull Boarding boarding) {}

    @Schema(name = "MissedInput")
    record MissedInput(@NotBlank @Size(max = 40) String booking) {}
}
