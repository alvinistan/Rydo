package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Shapes of the lists of the team. */
final class CarDeskDto {

    private CarDeskDto() {}

    @Schema(name = "CarTripPeriod", enumAsRef = true, description = "PLANNED: before the departure. UNDERWAY: from the departure until the owner finishes the trip")
    enum Period { PLANNED, UNDERWAY, ENDED }

    @Schema(name = "AdminCarTrip")
    record TripRow(
            @NotNull UUID id, @NotNull String reference, @NotNull CarTripDto.Status status, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull UUID ownerId, @NotNull String owner, @NotNull UUID vehicleId, @NotNull String vehicle,
            @NotNull String registrationNumber, @NotNull BigDecimal seatPrice, @NotNull Boolean negotiable, @NotNull Integer seats,
            @Schema(description = "Paid for") @NotNull Integer bookedSeats, @NotNull Boolean weekly,
            @Schema(description = "Why the team took it off sale or cancelled it. The owner sees it") String withdrawnReason) {}

    @Schema(name = "WithdrawCarTripInput")
    record WithdrawInput(@NotBlank @Size(max = 200) String reason) {}

    @Schema(name = "AdminCarBooking")
    record BookingRow(
            @NotNull UUID id, @NotNull String reference, @NotNull CarBookingDto.Status status,
            @Schema(description = "Empty when there is no name") @NotNull String passenger, @NotNull String owner, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer seats, @NotNull BigDecimal seatPrice,
            @Schema(description = "With the service fee") @NotNull BigDecimal total, @NotNull Instant createdAt) {}

    @Schema(name = "AdminCarPriceOffer")
    record OfferRow(
            @NotNull UUID id, @NotNull CarPriceOfferDto.Status status, @Schema(description = "Empty when there is no name") @NotNull String passenger,
            @NotNull String owner, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer seats,
            @Schema(description = "What the owner asks from everybody now") @NotNull BigDecimal askedPrice, @NotNull BigDecimal seatPrice,
            @NotNull Instant until, @Schema(description = "The booking at this price") String booking) {}

    @Schema(name = "CarRecordWho", enumAsRef = true)
    enum Who { PASSENGER, OWNER, TEAM, SYSTEM }

    @Schema(name = "CarRecordStep", enumAsRef = true)
    enum What {
        PRICE_OFFERED, PRICE_COUNTERED, PRICE_ACCEPTED, PRICE_REFUSED, OFFER_WITHDRAWN, OFFER_EXPIRED, SEATS_HELD, PAID, NOT_PAID, CANCELLED, TRAVELLED, NOT_THERE,
        COMMISSION, EARNING, MONEY_BACK, COMMISSION_BACK, EARNING_BACK, COMPLAINT_PAID
    }

    /** @param amount for offers the price of one seat, otherwise the whole sum */
    @Schema(name = "CarRecordEntry")
    record Step(@NotNull Instant at, @NotNull What what, @NotNull Who who, @Schema(description = "Missing when there is no name") String name, BigDecimal amount) {}

    @Schema(name = "CarRecordMoney")
    record Money(
            @Schema(description = "What stays paid after refunds") @NotNull BigDecimal paid, @Schema(description = "The part of it that is the service fee") @NotNull BigDecimal fee,
            @NotNull BigDecimal commission, @NotNull BigDecimal ownerGets,
            @Schema(description = "What the platform paid after complaints") @NotNull BigDecimal platformPaid) {}

    @Schema(name = "CarRecordPayout")
    record Payout(@NotNull UUID id, @NotNull LocalDate on, @NotNull Boolean paid) {}

    @Schema(name = "CarBookingRecord")
    record Trail(
            @NotNull BookingRow booking, @NotNull UUID ownerId, @NotNull String tripReference, @NotNull BigDecimal commissionPercent, @NotNull List<Step> steps,
            @Schema(description = "Missing until the booking is paid") Money money, @Schema(description = "Missing until the earning is in a payout") Payout payout) {}
}
