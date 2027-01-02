package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/** Shapes of shared trips, for owners and for passengers. */
final class CarTripDto {

    private CarTripDto() {}

    @Schema(name = "CarTripStatus")
    enum Status { DRAFT, PUBLISHED, IN_PROGRESS, COMPLETED, CANCELLED }

    @Schema(name = "CarTripWish")
    enum Wish { NO_SMOKING, PETS_WELCOME, QUIET, WOMEN_ONLY }

    @Schema(name = "CarTripProblem", description = "What stops a trip from going on sale")
    enum Problem {
        IN_THE_PAST, CLOSED, OWNER_NOT_APPROVED, CAR_NOT_APPROVED, CAR_PAPERS_END, DRIVER_NOT_APPROVED, LICENCE_ENDS, DRIVER_AWAY, BUSY, TOO_MANY_SEATS,
        DETOUR_TOO_LONG, PRICE_TOO_LOW, PRICE_TOO_HIGH
    }

    @Schema(name = "CarStopInput", description = "A place between the start and the end")
    record StopInput(
            @NotNull UUID placeId, @NotNull Boolean pickup, @NotNull Boolean dropoff, @Schema(description = "After the departure") @NotNull @Min(0) @Max(2160) Integer minutes) {}

    @Schema(name = "NewCarStop")
    record NewStop(@NotNull UUID placeId, @NotNull Boolean pickup, @NotNull Boolean dropoff) {}

    /** Everything about a trip but its day. Weekly trips keep this and repeat it. */
    @Schema(name = "CarJourney")
    record Journey(
            @NotNull UUID fromId, @NotNull UUID toId, @Schema(description = "From departure to arrival") @NotNull @Min(1) @Max(2160) Integer minutes,
            @NotNull @Size(max = 20) List<@Valid @NotNull StopInput> stops, @NotNull UUID vehicleId, @Schema(description = "Seats on offer") @NotNull @Min(1) @Max(60) Integer seats,
            @NotNull @DecimalMin("1") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal seatPrice,
            @NotNull @Min(0) @Max(1000) Integer detourKm,
            @Schema(description = "Bags for each person") @Min(0) @Max(20) Integer bags, @Schema(description = "The most that one bag may weigh") @Min(1) @Max(100) Integer bagKg,
            @NotNull Set<@NotNull Wish> wishes) {}

    @Schema(name = "CarTripInput")
    record TripInput(@Valid @NotNull Journey journey, @NotNull Instant departsAt) {}

    @Schema(name = "NewCarTrip")
    record NewTrip(
            @Valid @NotNull Journey journey, @NotNull Instant departsAt, @Schema(description = "Also writes the way back, as a trip of its own") Instant returnsAt) {}

    @Schema(name = "CarTripCancellation")
    record CancelInput(@Schema(description = "Must be true for a trip with paid seats. Everybody gets everything back") Boolean refundPassengers) {}

    @Schema(name = "CarSeatsInput")
    record SeatsInput(@NotNull @Min(1) @Max(60) Integer seats) {}

    /** @param seatNos of the seats that are not booked, exactly these are kept for women */
    @Schema(name = "CarLadiesSeatsInput")
    record LadiesInput(@NotNull @Size(max = 60) Set<@NotNull Integer> seatNos) {}

    @Schema(name = "CarTripStop")
    record StopView(@NotNull UUID id, @NotNull Places.Name place, @NotNull Boolean pickup, @NotNull Boolean dropoff, @NotNull Instant at) {}

    @Schema(name = "CarTrip")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull Status status, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt,
            @NotNull Instant arrivesAt, @Schema(description = "With the start and the end") @NotNull List<StopView> stops, @NotNull UUID vehicleId, @NotNull String vehicle,
            @NotNull String registrationNumber, @Schema(description = "Seats on offer") @NotNull Integer seats,
            @Schema(description = "The most that this trip may offer") @NotNull Integer mostSeats, @Schema(description = "Paid for") @NotNull Integer bookedSeats,
            @Schema(description = "Somebody is paying for them at this moment") @NotNull Integer heldSeats, @NotNull BigDecimal seatPrice,
            @Schema(description = "True once the trip was on sale") @NotNull Boolean priceFixed,
            @NotNull Integer detourKm, Integer bags, Integer bagKg, @NotNull List<Wish> wishes, @NotNull BigDecimal commissionPercent,
            @Schema(description = "The weekly trip it belongs to") UUID planId, @Schema(description = "The outward trip, when this is the way back") UUID returnOfId,
            @Schema(description = "Only for drafts") Problem problem, @Schema(description = "The owner can start it from this moment") @NotNull Instant startsFrom,
            Instant startedAt, Instant completedAt, @Schema(description = "Why the team took it off sale or cancelled it") String withdrawnReason) {}

    /** @param absent bookings whose passengers did not come. Everybody else has travelled */
    @Schema(name = "CarTripEnd")
    record EndInput(@NotNull @Size(max = 20) Set<@NotNull UUID> absent) {}

    @Schema(name = "SharedCarChoice")
    record CarChoice(
            @NotNull UUID id, @NotNull String registrationNumber, @NotNull String title, @NotNull Integer mostSeats,
            @Schema(description = "Also when the driver has another trip at that time") Problem problem) {}

    /** What the form needs to know at this time of travel. */
    @Schema(name = "CarTripChoices")
    record Choices(
            @NotNull List<CarChoice> cars, @NotNull BigDecimal commissionPercent, @NotNull Integer mostDetourKm,
            @Schema(description = "Empty without a limit") BigDecimal lowestPrice, @Schema(description = "Empty without a limit") BigDecimal highestPrice) {}

    // ---- every week

    @Schema(name = "CarTripPlanInput")
    record PlanInput(
            @Valid @NotNull Journey journey, @Schema(description = "1 is Monday") @NotEmpty Set<@NotNull @Min(1) @Max(7) Integer> weekdays,
            @Schema(example = "07:00") @NotNull @Pattern(regexp = "([01][0-9]|2[0-3]):[0-5][0-9]") String leaves, @NotNull LocalDate startsOn, LocalDate endsOn) {}

    @Schema(name = "CarTripPlanDay")
    record DayView(
            @NotNull LocalDate date, @Schema(description = "Missing when the day has no trip yet") UUID tripId, Status status, Integer seats, Integer bookedSeats,
            @Schema(description = "Why it is not on sale") Problem problem) {}

    @Schema(name = "CarTripPlan")
    record PlanView(
            @NotNull UUID id, @NotNull Boolean active, @NotNull Journey journey, @Schema(description = "All places of the journey") @NotNull List<Places.Name> places,
            @NotNull String vehicle, @NotNull List<Integer> weekdays, @NotNull String leaves, @NotNull LocalDate startsOn, LocalDate endsOn,
            @Schema(description = "The next days") @NotNull List<DayView> days) {}

    // ---- for passengers

    @Schema(name = "CarTripDay", description = "A day on which somebody can get on")
    record Day(@NotNull LocalDate date, @NotNull Integer cars, @NotNull BigDecimal lowestPrice) {}

    @Schema(name = "CarOffer")
    record Offer(
            @NotNull UUID id, @NotNull String owner, @NotNull String car, Integer year, @NotNull Boolean airConditioned, String transmission, Integer largeBags,
            @NotNull Places.Name from, @NotNull Places.Name to, @Schema(description = "Where and when this passenger gets on") @NotNull StopView pickup,
            @NotNull StopView dropoff, @NotNull Integer seats, @NotNull Integer freeSeats, @NotNull BigDecimal seatPrice,
            Integer bags, Integer bagKg, @NotNull List<Wish> wishes, @Schema(description = "Of the owner. Missing without reviews") CarReviewDto.Rating rating) {}

    @Schema(name = "CarSeatState")
    enum SeatState { AVAILABLE, PENDING, BOOKED, NOT_AVAILABLE }

    @Schema(name = "CarSeat")
    record SeatView(
            @NotNull Integer seatNo, @NotNull String label, @Schema(description = "PENDING: somebody is paying. NOT_AVAILABLE: the owner keeps it") @NotNull SeatState state,
            @Schema(description = "Kept for women. Always false for a seat that is taken, because nobody is told who sits there") @NotNull Boolean ladies) {}

    @Schema(name = "CarFeature")
    record FeatureView(@NotNull UUID id, @Schema(description = "true, a number or a text") @NotNull String value) {}

    @Schema(name = "CarOfferDetail")
    record OfferDetail(
            @NotNull Offer offer, @NotNull List<StopView> stops, @NotNull List<SeatView> seats, @NotNull List<FeatureView> features, @NotNull LocalDate ownerSince,
            @Schema(description = "How much longer the way may get for another place") @NotNull Integer detourKm) {}
}
