package app.marketplace.payments;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class CashDto {

    private CashDto() {}

    @Schema(name = "CashAgreement")
    record Agreement(@Schema(description = "For seats: the version of the notice that the van may change, which the passenger accepted") String transferNotice) {}

    @Schema(name = "CashReceipt")
    record Receipt(@NotNull String reference, @NotNull BigDecimal amount, @NotNull Instant at) {}

    @Schema(name = "BookingCash", description = "What the passenger pays the driver")
    record View(@NotNull BigDecimal due, @NotNull BigDecimal collected, @NotNull BigDecimal outstanding, @NotNull List<Receipt> receipts) {}

    @Schema(name = "CashPassenger")
    record Passenger(
            @NotNull String booking, @Schema(description = "Missing before the passenger details are released") String fullName, @Schema(description = "Empty for a whole van") @NotNull String seats,
            @NotNull BigDecimal due, @NotNull BigDecimal collected, @NotNull BigDecimal outstanding,
            @Schema(description = "Who took the cash, one entry for each time") @NotNull List<Taken> taken) {}

    @Schema(name = "CashTaken")
    record Taken(@NotNull String reference, @NotNull BigDecimal amount, @NotNull Instant at, @Schema(description = "Empty when this person has given no name") String by,
            @Schema(description = "Why the company took this record back. Then it does not count. Only for the company") String corrected,
            @Schema(description = "Whether the company can still take it back. Only for the company") Boolean mayCorrect) {}

    @Schema(name = "CashCorrection")
    record Correction(
            @Schema(description = "The receipt of the wrong record") @NotBlank String receipt,
            @NotBlank @Size(max = 300) String reason) {}

    @Schema(name = "TripCash", description = "Cash of one trip")
    record Trip(
            @NotNull BigDecimal due, @NotNull BigDecimal collected, @NotNull BigDecimal outstanding,
            @Schema(description = "False before the trip has started") @NotNull Boolean mayCollect, @NotNull List<Passenger> passengers) {}

    @Schema(name = "CashInput")
    record Input(
            @Schema(description = "Chosen by the app, so that a request that is sent twice counts once") @NotNull UUID id,
            @Schema(description = "The reference of the booking") @NotBlank String booking,
            @NotNull @Positive @Digits(integer = 10, fraction = 2) BigDecimal amount) {}

    @Schema(name = "MissingCash", description = "Cash of a finished trip that nobody has recorded")
    record Missing(
            @NotNull String booking, @NotNull UUID companyId, @NotNull String company, @NotNull Instant departsAt,
            @NotNull BigDecimal due, @NotNull BigDecimal outstanding) {}
}
