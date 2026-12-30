package app.marketplace.payments;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.UUID;

final class PaymentDto {

    private PaymentDto() {}

    @Schema(name = "PaymentStatus")
    enum Status { INITIATED, PENDING, SUCCESS, FAILED, EXPIRED, REFUND_PENDING, PARTIALLY_REFUNDED, REFUNDED }

    @Schema(name = "PaymentInput")
    record Input(@NotNull UUID bookingId) {}

    @Schema(name = "TestPaymentResult")
    record TestResult(@NotNull Boolean paid) {}

    @Schema(name = "Payment")
    record View(
            @NotNull UUID id, @NotNull UUID bookingId, @NotNull BigDecimal amount, @NotNull Status status,
            @Schema(description = "Where the passenger pays") String checkoutUrl,
            @Schema(description = "True when no real provider is connected and no money moves") @NotNull Boolean test) {}
}
