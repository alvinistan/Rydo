package app.marketplace.payments;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

final class PaymentDto {

    private PaymentDto() {}

    @Schema(name = "PaymentStatus")
    enum Status { INITIATED, PENDING, SUCCESS, FAILED, EXPIRED, REFUND_PENDING, PARTIALLY_REFUNDED, REFUNDED }

    @Schema(name = "PaymentService", description = "VAN: Seat Reservation and Full Van Hire")
    enum Service { VAN, CAR_SHARING }

    @Schema(name = "PaymentInput")
    record Input(
            @NotNull UUID bookingId,
            @Schema(description = "The version of the notice that the van may change, which the passenger accepted. Needed for seats, not for a whole van") @Size(max = 20)
            String transferNotice,
            @Schema(description = "Set to pay an approved extra charge of the booking and not its fare") UUID chargeId,
            @Schema(description = "Which service the booking belongs to. VAN when it is left out") Service service) {}

    @Schema(name = "TestPaymentResult")
    record TestResult(@NotNull Boolean paid) {}

    @Schema(name = "Payment")
    record View(
            @NotNull UUID id, @NotNull UUID bookingId, @Schema(description = "Set when this pays an extra charge") UUID chargeId, @NotNull Service service,
            @NotNull BigDecimal amount, @NotNull Status status,
            @Schema(description = "Where the passenger pays") String checkoutUrl,
            @Schema(description = "True when no real provider is connected and no money moves") @NotNull Boolean test) {}

    @Schema(name = "BookingPayment", description = "One payment of a booking, for admins")
    record OfBooking(
            @NotNull UUID id, @Schema(description = "The number of the payment company") String reference, @NotNull BigDecimal amount, @NotNull Status status,
            @NotNull Instant createdAt, @NotNull Boolean extraCharge, @Schema(description = "What the payment company kept. Known when the money arrived") BigDecimal fee,
            @Schema(description = "The deposit that brought the money to the bank") String depositReference, LocalDate depositedOn, @NotNull Boolean test) {}
}
