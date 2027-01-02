package app.marketplace.privatehire;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class ChargeDto {

    private ChargeDto() {}

    @Schema(name = "ChargeType")
    enum Type { WAITING, EXTRA_STOP, ROUTE_CHANGE, NIGHT, TOLL, PARKING, OTHER }

    @Schema(name = "ChargeStatus")
    enum Status { PENDING_APPROVAL, APPROVED, REJECTED, WITHDRAWN, PAID }

    @Schema(name = "ChargeLimit")
    record Limit(@NotNull Type type, @Schema(description = "The most for one charge") @NotNull BigDecimal maximum) {}

    @Schema(name = "ChargeSettings")
    record Settings(
            @Schema(description = "While this is off nobody can ask for an extra charge") @NotNull boolean enabled,
            @Schema(description = "What can be asked for. Empty while it is off") @NotNull List<Limit> kinds) {}

    @Schema(name = "ChargeInput")
    record Input(
            @NotNull UUID tripId, @NotNull Type type, @Schema(description = "What the passenger reads") @NotBlank @Size(max = 200) String note,
            @NotNull @DecimalMin("1") @Digits(integer = 8, fraction = 2) BigDecimal amount) {}

    @Schema(name = "DriverChargeInput")
    record DriverInput(
            @NotNull Type type, @Schema(description = "What the passenger reads") @NotBlank @Size(max = 200) String note,
            @NotNull @DecimalMin("1") @Digits(integer = 8, fraction = 2) BigDecimal amount) {}

    @Schema(name = "Charge")
    record View(
            @NotNull UUID id, @NotNull UUID bookingId, @NotNull Type type, @NotNull String note, @NotNull BigDecimal amount, @NotNull Status status,
            @NotNull Instant createdAt, Instant decidedAt) {}
}
