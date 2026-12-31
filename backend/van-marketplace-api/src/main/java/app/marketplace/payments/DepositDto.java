package app.marketplace.payments;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

final class DepositDto {

    private DepositDto() {}

    @Schema(name = "WaitingPayment", description = "A payment that has not reached the bank account of the platform")
    record Waiting(
            @NotNull UUID id, @Schema(description = "The number of the payment company") String reference, @NotNull String booking, @NotNull BigDecimal amount,
            @NotNull Instant paidAt, @Schema(description = "Money goes or went back to the passenger") @NotNull Boolean refunded, @NotNull Boolean test,
            @Schema(description = "Should have reached the bank by now") @NotNull Boolean late) {}

    @Schema(name = "Deposit")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull LocalDate receivedOn, @NotNull Integer payments, @NotNull BigDecimal paymentsTotal,
            @NotNull BigDecimal fee, @NotNull BigDecimal refunds, @NotNull BigDecimal arrived, @NotNull Boolean test) {}

    @Schema(name = "Reconciliation")
    record Reconciliation(@Schema(description = "A payment is late after this many days") @NotNull Integer lateAfterDays, @NotNull List<Waiting> waiting, @NotNull List<View> deposits) {}

    @Schema(name = "DepositInput")
    record Input(
            @Schema(description = "The number of the deposit on the bank statement") @NotBlank @Size(max = 100) String reference,
            @NotNull @PastOrPresent LocalDate receivedOn, @NotEmpty @Size(max = 1000) List<@NotNull UUID> paymentIds,
            @NotNull @DecimalMin("0") @Digits(integer = 10, fraction = 2) BigDecimal fee,
            @Schema(description = "Refunds that the payment company took off") @NotNull @DecimalMin("0") @Digits(integer = 10, fraction = 2) BigDecimal refunds,
            @NotNull @Digits(integer = 10, fraction = 2) BigDecimal arrived) {}
}
