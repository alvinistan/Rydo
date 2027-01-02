package app.marketplace.refunds;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

final class RefundDto {

    private RefundDto() {}

    @Schema(name = "RefundStatus")
    enum Status { REQUESTED, APPROVED, SENT, SUCCEEDED, FAILED, REJECTED }

    @Schema(name = "RefundReason")
    enum Reason { PASSENGER_CANCELLED, MOVE_REFUSED, TRIP_CANCELLED, PAID_TWICE, PAID_TOO_LATE, WRONG_AMOUNT, COMPLAINT, TEAM_CANCELLED, PRICE_DIFFERENCE, TOKEN_REFUNDED }

    @Schema(name = "Refund")
    record View(
            @NotNull UUID id, @NotNull BigDecimal amount, @NotNull BigDecimal paid, @NotNull Reason reason, @NotNull Status status,
            @Schema(description = "True when an extra charge comes back and not the fare") @NotNull Boolean extraCharge, @NotNull Instant createdAt, Instant sentAt,
            Instant finishedAt, @Schema(description = "True when no real provider is connected and no money moves") @NotNull Boolean test) {}

    @Schema(name = "AdminRefund")
    record AdminView(
            @NotNull UUID id, @NotNull String booking, @NotNull String passenger, @NotNull BigDecimal amount, @NotNull BigDecimal paid, @NotNull Reason reason,
            @NotNull Status status, @NotNull Instant createdAt, Instant sentAt, Instant finishedAt, String bankReference, @NotNull Boolean test) {}

    @Schema(name = "RefundArrival")
    record ArrivalInput(@Schema(description = "The number of the bank or the payment company") @NotBlank @Size(max = 100) String reference) {}
}
