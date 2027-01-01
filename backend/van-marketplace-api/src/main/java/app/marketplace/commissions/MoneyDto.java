package app.marketplace.commissions;

import app.marketplace.locations.Places;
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

    @Schema(name = "CompanyPayoutState", description = "WAITS: in no payout statement yet")
    enum CompanyPayout { NOTHING, WAITS, IN_STATEMENT }

    @Schema(name = "CompanyOfTrip")
    record CompanyOfTrip(
            @NotNull String company, @NotNull BigDecimal customers, @NotNull BigDecimal commission,
            @Schema(description = "Earned with passengers who came from another company, less what left with passengers who were moved away") @NotNull BigDecimal moved,
            @Schema(description = "Passengers paid this to the driver, so the company has it already") @NotNull BigDecimal cash,
            @Schema(description = "Below zero when the company owes something") @NotNull BigDecimal toBank, @NotNull CompanyPayout state) {}

    @Schema(name = "TripMoney", description = "A trip with the trips that its passengers were moved to or came from. The parts add up to what the passengers paid")
    record OfTrip(
            @NotNull Instant departsAt, @NotNull Places.Name from, @NotNull Places.Name to, @Schema(description = "Bookings that were moved") @NotNull Integer moved,
            @NotNull BigDecimal customers, @NotNull BigDecimal commission,
            @Schema(description = "Price differences for the platform, less what it paid for complaints") @NotNull BigDecimal differences,
            @Schema(description = "Price differences that belong to nobody yet") @NotNull BigDecimal held, @NotNull List<CompanyOfTrip> companies) {}

    @Schema(name = "CompanyBookingState")
    enum CompanyBookingState { CONFIRMED, COMPLETED, CANCELLED, NO_SHOW, MOVED_AWAY }

    @Schema(name = "CompanyBooking")
    record CompanyBooking(
            @Schema(description = "Missing while the passenger details are not released") String reference, @Schema(description = "One of the travellers, or the contact person of a full van. Missing while the passenger details are not released") String passenger, @NotNull Integer people, @NotNull Boolean fullVan,
            @Schema(description = "The own trip, also when the passenger was moved away from it") @NotNull UUID tripId, @NotNull Instant departsAt,
            @NotNull Places.Name from, @NotNull Places.Name to, @Schema(description = "What the passenger agreed to pay") @NotNull BigDecimal fare,
            @Schema(description = "What the platform keeps of the money of this company. Zero for a passenger who came from another company") @NotNull BigDecimal commission,
            @Schema(description = "After cancellations, moves and complaints") @NotNull BigDecimal earns,
            @Schema(description = "Paid to the driver") @NotNull Boolean cash, @NotNull CompanyBookingState state) {}

    @Schema(name = "CompanyBookingPage")
    record CompanyBookingPage(
            @NotNull List<CompanyBooking> bookings, @Schema(description = "Pass it as before to get older bookings. Missing at the end") Long next) {}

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
