package app.marketplace.bookings;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class ChangeDto {

    private ChangeDto() {}

    @Schema(name = "TicketHoldStatus", description = "EXPIRED: nobody used it in time")
    enum HoldStatus { HELD, USED, REFUNDED, EXPIRED }

    @Schema(name = "BookingLink")
    record Link(@NotNull UUID id, @NotNull String reference) {}

    @Schema(name = "TicketHold", description = "A paid ticket that waits for another date. The token works once, and only for this passenger")
    record Hold(
            @NotNull String token, @NotNull HoldStatus status, @NotNull BigDecimal value, @NotNull Instant validUntil, @NotNull Instant heldAt, @NotNull Integer seats,
            @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant firstDeparture, @NotNull Link booking,
            @Schema(description = "The booking that it was used for") Link usedFor) {}

    @Schema(name = "BookingOptions", description = "What the passenger can still do with a paid booking instead of cancelling it")
    record Options(
            @NotNull Boolean move, @Schema(description = "Until when the seats can be moved to another trip") @NotNull Instant moveUntil,
            @NotNull Boolean hold, @Schema(description = "Until when the ticket can be held") @NotNull Instant holdUntil,
            @Schema(description = "How many months the token of a held ticket is valid") @NotNull Integer tokenMonths) {}

    @Schema(name = "ChangeTrip", description = "A trip on the same route with enough free seats")
    record Trip(
            @NotNull UUID tripId, @NotNull String company, @NotNull String vehicle, @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull Integer freeSeats,
            @NotNull BigDecimal seatPrice, @Schema(description = "For all seats of the booking") @NotNull BigDecimal price,
            @Schema(description = "What the passenger still has to pay") @NotNull BigDecimal toPay, @Schema(description = "What goes back to the passenger") @NotNull BigDecimal back) {}

    @Schema(name = "ChangeTrips")
    record Trips(@Schema(description = "What the seats were paid with") @NotNull BigDecimal value, @NotNull Integer seats, @NotNull List<Trip> trips) {}

    @Schema(name = "BookingChangeInput")
    record Input(
            @NotNull UUID tripId, @Schema(description = "The price of all seats on the new trip that the passenger was shown") @NotNull BigDecimal price) {}

    @Schema(name = "AdminBookingChangeInput")
    record AdminInput(@NotNull UUID tripId, @NotNull BigDecimal price, @NotBlank @Size(max = 300) String reason) {}

    @Schema(name = "AdminReason")
    record ReasonInput(@NotBlank @Size(max = 300) String reason) {}

    @Schema(name = "AdminCancellationInput")
    record AdminCancelInput(
            @Schema(description = "True: as the terms of the booking say. False: another amount, decided by the admin") @NotNull Boolean byPolicy,
            @Schema(description = "What goes back. With byPolicy: the amount that the admin was shown") @NotNull BigDecimal refund,
            @NotBlank @Size(max = 300) String reason) {}
}
