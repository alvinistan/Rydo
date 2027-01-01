package app.marketplace.privatehire;

import app.marketplace.locations.Places;
import app.marketplace.owners.CompanyRatings;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class HireDto {

    private HireDto() {}

    @Schema(name = "HireRequestStatus")
    enum RequestStatus { OPEN, ACCEPTED, EXPIRED, CANCELLED }

    @Schema(name = "HireQuoteStatus", description = "ACCEPTED: the passenger pays or has paid. DECLINED: another company got the trip")
    enum QuoteStatus { OFFERED, ACCEPTED, DECLINED, EXPIRED, WITHDRAWN }

    @Schema(name = "HireRequestInput")
    record RequestInput(
            @NotNull UUID fromId, @NotNull UUID toId, @NotNull Instant departsAt, @NotNull @Min(1) @Max(100) Integer passengers,
            @NotNull @Min(0) @Max(100) Integer largeBags, @Schema(description = "The size that the passenger would like") UUID categoryId,
            @NotNull Boolean airConditioned, @Size(max = 500) String note) {}

    @Schema(name = "HireQuoteInput")
    record QuoteInput(
            @NotNull UUID requestId, @NotNull UUID vehicleId, @NotNull UUID driverId,
            @NotNull @DecimalMin("1") @DecimalMax("10000000") @Digits(integer = 8, fraction = 2) BigDecimal price, @NotNull Boolean fuelIncluded,
            @NotNull Boolean tollsIncluded, @NotNull Boolean parkingIncluded, @NotNull @Min(0) @Max(12) Integer waitingHoursIncluded,
            @DecimalMin("1") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal extraHourPrice) {}

    @Schema(name = "HireAcceptance")
    record AcceptInput(
            @Schema(description = "The person whom the driver can call") @NotBlank @Size(max = 100) String fullName,
            @Schema(description = "With the country, such as +94775550142") @NotNull @Pattern(regexp = "\\+[1-9]\\d{7,14}") String phone,
            @Schema(description = "How many of the passengers are women. Missing when it is not stated") @Min(0) Integer women, @Min(0) Integer men) {}

    @Schema(name = "HireBooking")
    record Accepted(@NotNull UUID bookingId) {}

    @Schema(name = "HireQuote")
    record QuoteView(
            @NotNull UUID id, @NotNull QuoteStatus status, @NotNull String company, @NotNull String vehicle, @NotNull Integer seats,
            @NotNull Boolean airConditioned, @NotNull BigDecimal price, @NotNull Boolean fuelIncluded, @NotNull Boolean tollsIncluded,
            @NotNull Boolean parkingIncluded, @NotNull Integer waitingHoursIncluded, BigDecimal extraHourPrice,
            @Schema(description = "Empty when nobody has rated the company yet") CompanyRatings.Rating rating,
            @Schema(description = "Only for the passenger who has accepted this price") UUID bookingId) {}

    @Schema(name = "HireRequest")
    record RequestView(
            @NotNull UUID id, @NotNull RequestStatus status, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt,
            @Schema(description = "Estimated") @NotNull Instant arrivesAt, @NotNull Integer distanceKm, @NotNull Integer passengers,
            @NotNull Integer largeBags, UUID categoryId, @NotNull Boolean airConditioned, String note, @NotNull Instant answersUntil,
            @Schema(description = "Until when a price can be accepted") @NotNull Instant pricesUntil,
            @Schema(description = "The cheapest first. A company sees only its own") @NotNull List<QuoteView> quotes) {}

    @Schema(name = "HireSeatTrip")
    record SeatTripView(@NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt) {}

    @Schema(name = "HireDriverChoice")
    record DriverChoice(@NotNull UUID id, @NotNull String fullName) {}

    @Schema(name = "HireVanChoice")
    record VanChoice(
            @NotNull UUID id, @NotNull String registrationNumber, @NotNull String title, @NotNull Integer seats, @NotNull Boolean airConditioned,
            @NotNull BigDecimal commissionPercent, @Schema(description = "The usual driver comes first") @NotNull List<DriverChoice> drivers,
            @Schema(description = "Seat trips without customers that pause while the passenger pays") @NotNull List<SeatTripView> givesWay) {}
}
