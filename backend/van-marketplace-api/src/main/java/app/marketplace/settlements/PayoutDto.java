package app.marketplace.settlements;

import app.marketplace.commissions.Earnings;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

final class PayoutDto {

    private PayoutDto() {}

    @Schema(name = "PayoutService", description = "VAN: Seat Reservation and Full Van Hire. Car owners have their own statements, rule and bank lists")
    enum PayoutService { VAN, CAR_SHARING }

    @Schema(name = "PayoutState", description = "NEXT_TIME: too small or less than nothing, so it moves to the next statement. NO_ACCOUNT: waits for an approved bank account. ON_HOLD: an admin looks at something first")
    enum State { TO_APPROVE, NO_ACCOUNT, READY, SENT, PAID, RETURNED, NEXT_TIME, ON_HOLD }

    @Schema(name = "Payout", description = "One statement: what passengers paid, what was taken off and what goes to the bank")
    record View(
            @NotNull UUID id, @NotNull PayoutService service, @NotNull LocalDate payoutOn, @NotNull BigDecimal customers, @NotNull BigDecimal commission,
            @Schema(description = "Earned with passengers who came from another company, less what left with passengers who were moved away") @NotNull BigDecimal moved,
            @Schema(description = "Passengers paid this to the drivers, so the company has it already") @NotNull BigDecimal cash,
            @Schema(description = "From the statement before. Below zero when the company owed something") @NotNull BigDecimal broughtForward,
            @NotNull BigDecimal amount, @NotNull State state, @Schema(description = "The number on the bank statement") String reference, String bank,
            @Schema(description = "Last four digits of the account") String accountEndsWith, Instant paidAt) {}

    @Schema(name = "PayoutDetail")
    record Detail(@NotNull View payout, @NotNull List<Earnings.OfTrip> trips) {}

    @Schema(name = "ExpectedEarning")
    record Expected(@NotNull Earnings.OfTrip trip, @Schema(description = "The payout day that is likely") @NotNull LocalDate expectedOn) {}

    @Schema(name = "CompanyEarnings")
    record Overview(
            @NotNull LocalDate nextPayoutOn, @Schema(description = "What the next payout would be now") @NotNull BigDecimal nextAmount,
            @NotNull BigDecimal broughtForward, @Schema(description = "Smaller amounts wait for the next payout") @NotNull BigDecimal smallestPayout,
            @Schema(description = "Empty while no bank account is approved") String bank, String accountEndsWith,
            @Schema(description = "No money is sent since then, because an admin looks at something first. Usually empty") Instant heldSince,
            @NotNull List<Expected> waiting, @NotNull List<View> payouts) {}

    @Schema(name = "AdminPayout")
    record AdminView(
            @NotNull View payout, @NotNull UUID companyId, @NotNull String company, UUID transferId, UUID fileId,
            @Schema(description = "Why the bank sent the money back") String returnedBecause,
            @Schema(description = "Why an admin holds the payouts of this owner. Never shown to the owner") String heldBecause) {}

    @Schema(name = "PayoutHold")
    record Hold(
            @NotNull UUID id, @NotNull String reason, @NotNull Instant placedAt, @NotNull String placedBy, @Schema(description = "Empty while it lasts") Instant releasedAt,
            String releasedBy) {}

    @Schema(name = "PayoutHoldInput")
    record HoldInput(@Schema(description = "Only admins read it") @NotBlank @Size(min = 3, max = 300) String reason) {}

    @Schema(name = "PayoutFile", description = "A list of transfers for the bank")
    record FileView(
            @NotNull UUID id, @NotNull Instant createdAt, @NotNull Integer transfers, @NotNull BigDecimal total, @NotNull Integer paid, @NotNull Integer returned) {}

    @Schema(name = "PayoutBoard")
    record Board(@NotNull List<AdminView> payouts, @NotNull List<FileView> files) {}

    @Schema(name = "PayoutConfirmation")
    record Confirmation(@Schema(description = "The number of the bank") @NotBlank @Size(max = 100) String bankReference) {}

    @Schema(name = "PayoutReturn")
    record Return(@NotBlank @Size(max = 300) String reason) {}
}
