package app.marketplace.commissions;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class MoneyDto {

    private MoneyDto() {}

    @Schema(name = "MoneyStep")
    enum Entry { BOOKING, TRANSFER_OUT, TRANSFER_IN, DIFFERENCE, DIFFERENCE_SHARE, REFUND, COMPLAINT }

    @Schema(name = "MoneyLine")
    record Line(
            @NotNull UUID id, @NotNull Instant at, @NotNull Entry entry, @Schema(description = "Empty for lines of the platform") String company,
            @Schema(description = "Change of what the passenger pays") @NotNull BigDecimal customer, @NotNull BigDecimal commission,
            @Schema(description = "Change of what this company earns") @NotNull BigDecimal companyEarns,
            @Schema(description = "Change of the price difference that belongs to nobody yet") @NotNull BigDecimal held,
            @Schema(description = "Part of the difference that the platform keeps, or below zero what it paid for a complaint") @NotNull BigDecimal platform) {}

    @Schema(name = "CompanyShare")
    record Share(@NotNull String company, @NotNull BigDecimal earns) {}

    @Schema(name = "BookingMoney", description = "Where the money of a booking went. The parts always add up to what the passenger paid")
    record Trail(
            @NotNull String reference, @NotNull UUID bookingId, @NotNull BigDecimal customer, @NotNull BigDecimal commission, @NotNull BigDecimal held,
            @NotNull BigDecimal platformDifference, @NotNull List<Share> companies, @NotNull List<Line> lines) {}

    @Schema(name = "PriceDifferenceState")
    enum DifferenceState { NOTHING_LEFT, TRIP_NOT_FINISHED, DECISION_NEEDED, GIVEN_OUT }

    @Schema(name = "PriceDifference", description = "What is left of a moved booking after the new company got its own price")
    record Difference(
            @NotNull UUID bookingId, @NotNull String reference, @NotNull String firstCompany, @NotNull String newCompany,
            @Schema(description = "What the passenger pays, without the commission") @NotNull BigDecimal afterCommission,
            @Schema(description = "What the new company charges for the same seats") @NotNull BigDecimal newCompanyPrice, @NotNull BigDecimal newCompanyGets,
            @NotNull BigDecimal difference, @Schema(description = "Empty while the difference is held") BigDecimal platformGets,
            @Schema(description = "Empty while the difference is held") BigDecimal firstCompanyGets,
            @Schema(description = "Commission and its part of the difference") @NotNull BigDecimal platformInTotal,
            @Schema(description = "An admin decides about each difference") @NotNull Boolean decidedEachTime, @NotNull DifferenceState state,
            @NotNull Instant movedAt) {}

    @Schema(name = "PriceDifferenceDecision")
    record Decision(
            @Schema(description = "The first company gets the rest") @NotNull @DecimalMin("0") @DecimalMax("100") @Digits(integer = 3, fraction = 2) BigDecimal platformPercent,
            @NotBlank @Size(max = 300) String reason) {}
}
