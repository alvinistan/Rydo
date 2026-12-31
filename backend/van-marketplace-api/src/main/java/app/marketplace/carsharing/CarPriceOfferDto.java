package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Shapes of price offers. The offers of a search are trips and have nothing to do with these. */
final class CarPriceOfferDto {

    private CarPriceOfferDto() {}

    @Schema(name = "CarPriceOfferStatus", description = "SENT: the owner has to answer. COUNTERED: the passenger has to answer. ACCEPTED: can be booked")
    enum Status { SENT, COUNTERED, ACCEPTED, REFUSED, WITHDRAWN, EXPIRED }

    @Schema(name = "CarPriceOfferAction")
    enum Action { OFFER, COUNTER, ACCEPT, REFUSE, WITHDRAW, EXPIRE }

    @Schema(name = "CarPriceOfferInput")
    record NewOffer(
            @NotNull @Min(1) @Max(20) Integer seats, @Schema(description = "For one seat") @NotNull @DecimalMin("1") @DecimalMax("1000000")
            @Digits(integer = 7, fraction = 2) BigDecimal seatPrice, @Size(max = 300) String message) {}

    @Schema(name = "CarCounterOfferInput")
    record Counter(
            @Schema(description = "For one seat") @NotNull @DecimalMin("1") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal seatPrice,
            @Size(max = 300) String message) {}

    @Schema(name = "CarPriceAcceptance")
    record Acceptance(@Schema(description = "The price for a seat that the person saw. Refused when it is not the last one") @NotNull BigDecimal seatPrice) {}

    @Schema(name = "CarPriceOfferStep")
    record Step(
            @NotNull Action action, @Schema(description = "False for the owner, and when the time ran out") @NotNull Boolean byPassenger, BigDecimal seatPrice,
            String message, @NotNull Instant at) {}

    @Schema(name = "CarPriceOffer")
    record View(
            @NotNull UUID id, @NotNull Status status, @NotNull UUID tripId, @NotNull String car, @NotNull String owner,
            @Schema(description = "Empty when the passenger has not given a name yet") @NotNull String passenger, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer seats,
            @Schema(description = "What the owner asks from everybody now") @NotNull BigDecimal askedPrice,
            @Schema(description = "The last price for one seat") @NotNull BigDecimal seatPrice, @NotNull BigDecimal total,
            @Schema(description = "Until when to answer, or to book an accepted price. Missing for closed offers") Instant until,
            @Schema(description = "Whether the side that has to answer may name another price") @NotNull Boolean mayCounter,
            @Schema(description = "Of a new price. Missing when no new price is possible") BigDecimal lowestPrice,
            @Schema(description = "Only for the owner") BigDecimal commissionPercent,
            @Schema(description = "Of the passenger, only for the owner. Missing without reviews") CarReviewDto.Rating passengerRating,
            @Schema(description = "The booking that uses the accepted price") UUID bookingId, @Schema(description = "In order") @NotNull List<Step> steps) {}
}
