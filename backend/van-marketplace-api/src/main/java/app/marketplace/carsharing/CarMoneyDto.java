package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class CarMoneyDto {

    private CarMoneyDto() {}

    @Schema(name = "CarTripEarnings")
    record TripEarnings(
            @NotNull UUID tripId, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull CarTripDto.Status status,
            @Schema(description = "Seats that are booked and paid") @NotNull Integer seats,
            @Schema(description = "What the passengers paid for seats, without what went back") @NotNull BigDecimal fares, @NotNull BigDecimal commission,
            @NotNull BigDecimal earns) {}

    @Schema(name = "CarEarnings", description = "What an owner earns with shared seats, after the commission")
    record Earnings(
            @Schema(description = "Of trips that are not over yet") @NotNull BigDecimal coming, @Schema(description = "Of trips that are over") @NotNull BigDecimal earned,
            @NotNull List<TripEarnings> trips) {}
}
