package app.marketplace.commissions;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class MoneyDto {

    private MoneyDto() {}

    @Schema(name = "MoneyStep")
    enum Entry { BOOKING, TRANSFER_OUT, TRANSFER_IN, DIFFERENCE, DIFFERENCE_SHARE, REFUND }

    @Schema(name = "MoneyLine")
    record Line(
            @NotNull UUID id, @NotNull Instant at, @NotNull Entry entry, @Schema(description = "Empty for lines of the platform") String company,
            @Schema(description = "Change of what the passenger pays") @NotNull BigDecimal customer, @NotNull BigDecimal commission,
            @Schema(description = "Change of what this company earns") @NotNull BigDecimal companyEarns,
            @Schema(description = "Change of the price difference that belongs to nobody yet") @NotNull BigDecimal held,
            @Schema(description = "Part of the difference that the platform keeps") @NotNull BigDecimal platform) {}

    @Schema(name = "CompanyShare")
    record Share(@NotNull String company, @NotNull BigDecimal earns) {}

    @Schema(name = "BookingMoney", description = "Where the money of a booking went. The parts always add up to what the passenger paid")
    record Trail(
            @NotNull String reference, @NotNull UUID bookingId, @NotNull BigDecimal customer, @NotNull BigDecimal commission, @NotNull BigDecimal held,
            @NotNull BigDecimal platformDifference, @NotNull List<Share> companies, @NotNull List<Line> lines) {}
}
