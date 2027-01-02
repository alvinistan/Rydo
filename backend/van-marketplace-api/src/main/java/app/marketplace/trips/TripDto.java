package app.marketplace.trips;

import app.marketplace.locations.Places;
import app.marketplace.owners.CompanyRatings;
import app.marketplace.pricing.Pricing;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;

final class TripDto {

    private TripDto() {}

    @Schema(name = "SellingMode", description = "SEAT_ONLY: single seats. PRIVATE_ONLY: the whole van. FLEXIBLE: whichever is booked first")
    enum Mode { SEAT_ONLY, PRIVATE_ONLY, FLEXIBLE }

    @Schema(name = "TripStatus")
    enum Status { DRAFT, PUBLISHED, PAUSED, WITHDRAWN, IN_PROGRESS, COMPLETED, CANCELLED }

    @Schema(name = "TripProduct")
    enum Product { RETURN_TRIP, SCHEDULED, PRIVATE_HIRE }

    @Schema(name = "TripStopKind")
    enum StopKind { PICKUP, DROPOFF }

    @Schema(name = "TripStopInput")
    record StopInput(@NotNull UUID placeId, @NotNull StopKind kind, @NotNull Instant at) {}

    /** Without stops, people get on at the start and off at the end. */
    @Schema(name = "TripInput")
    record TripInput(
            @NotNull UUID fromId, @NotNull UUID toId, @NotNull Instant departsAt, @NotNull Instant arrivesAt,
            @NotNull @Size(max = 20) List<@Valid @NotNull StopInput> stops, @NotNull UUID vehicleId, @NotNull Mode mode,
            @DecimalMin("1") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal seatPrice,
            @DecimalMin("1") @DecimalMax("10000000") @Digits(integer = 8, fraction = 2) BigDecimal wholeVehiclePrice,
            @Schema(description = "Passengers of other companies may be moved to this trip") @NotNull Boolean acceptsTransfers,
            @Size(max = 500) String description,
            @Schema(description = "Numbers of the seats that are not for sale on this trip. Without it, as in the usual layout of the van")
            @Size(max = 60) Set<@NotBlank @Size(max = 10) String> closedSeats) {}

    @Schema(name = "TripSeatsInput")
    record SeatsInput(
            @Schema(description = "Numbers of all seats that are not for sale on this trip. The others are") @NotNull @Size(max = 60)
            Set<@NotBlank @Size(max = 10) String> closedSeats) {}

    @Schema(name = "TripDriverInput")
    record DriverInput(@NotNull UUID driverId) {}

    @Schema(name = "TripDriverReplacement")
    record Replacement(@NotNull UUID driverId, @NotBlank @Size(max = 300) String reason) {}

    @Schema(name = "TripCancellation")
    record CancelInput(
            @NotBlank @Size(max = 300) String reason,
            @Schema(description = "Must be true for a trip with passengers. They all get the whole price back") Boolean refundPassengers) {}

    @Schema(name = "TripStop")
    record StopView(
            @NotNull UUID id, @NotNull Places.Name place, @NotNull Double latitude, @NotNull Double longitude, @NotNull StopKind kind, @NotNull Instant at) {}

    @Schema(name = "TripVehicle")
    record VehicleView(@NotNull UUID id, @NotNull String registrationNumber, @NotNull String title) {}

    @Schema(name = "TripDriver")
    record DriverView(@NotNull UUID id, @NotNull String fullName, @NotNull String phone, @NotNull Boolean acknowledged) {}

    @Schema(name = "Trip")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull Product product, @NotNull Status status, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull List<StopView> stops,
            @NotNull VehicleView vehicle, @Schema(description = "Empty until the trip is on sale") DriverView driver, @NotNull Mode mode,
            @Schema(description = "Set by the first confirmed booking") Mode lockedMode, BigDecimal seatPrice, BigDecimal wholeVehiclePrice,
            @NotNull Boolean acceptsTransfers, String description,
            @Schema(description = "Seats that are for sale or sold") @NotNull Integer seats, @NotNull Integer seatsBooked, @NotNull Integer seatsHeld,
            @Schema(description = "All passenger seats of the van, also those that are not for sale") @NotNull Integer totalSeats,
            @Schema(description = "Numbers of the seats that are not for sale on this trip") @NotNull List<String> closedSeats,
            @Schema(description = "The company chose the seats for this trip. Otherwise they follow the van") @NotNull Boolean ownSeats, @NotNull BigDecimal commissionPercent,
            @Schema(description = "From when the trip can be started") @NotNull Instant startsFrom, Instant startedAt, Instant completedAt) {}

    @Schema(name = "VanProblem")
    enum VanProblem { NOT_APPROVED, PAPERS_END, BUSY, NO_SEATS }

    @Schema(name = "TripDriverProblem")
    enum DriverProblem { NOT_APPROVED, LICENCE_ENDS, AWAY, BUSY }

    @Schema(name = "TripDriverChoice")
    record DriverChoice(
            @NotNull UUID id, @NotNull String fullName, @Schema(description = "PRIMARY or BACKUP of this van, empty for others") String role,
            DriverProblem problem) {}

    @Schema(name = "TripPlanSeat", description = "A seat in the usual layout of a van")
    record PlanSeat(@NotNull String label, @NotNull Integer row, @NotNull Integer column, @NotNull Boolean ladies, @NotNull Boolean closed) {}

    /** The usual driver comes first. */
    @Schema(name = "TripVanChoice")
    record VanChoice(
            @NotNull UUID id, @NotNull String registrationNumber, @NotNull String title,
            @Schema(description = "Seats that are usually for sale") @NotNull Integer seats, @NotNull List<PlanSeat> layout,
            @Schema(description = "The van has no seats to sell one by one") @NotNull Boolean wholeOnly,
            @Schema(description = "What the platform takes from each sale") @NotNull BigDecimal commissionPercent, VanProblem problem,
            @NotNull List<DriverChoice> drivers) {}

    /** Without prices, because a driver sees no money of the company. */
    @Schema(name = "DriverTrip")
    record DriverTrip(
            @NotNull UUID id, @NotNull String reference, @NotNull Status status, @NotNull String company, @NotNull VehicleView vehicle,
            @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull List<StopView> stops,
            @NotNull Integer seats, @NotNull Integer bookedSeats, @NotNull Boolean acknowledged,
            @Schema(description = "From when the trip can be started") @NotNull Instant startsFrom, Instant startedAt, Instant completedAt) {}

    // ---- for passengers

    @Schema(name = "TripOffer")
    record Offer(
            @NotNull UUID id, @NotNull Product product, @NotNull String company, @NotNull String vehicle, @NotNull String brand, String roofType,
            @NotNull UUID categoryId,
            @NotNull Boolean airConditioned, Integer luggagePieces, String luggageNote, @NotNull List<UUID> features, @NotNull Places.Name from,
            @NotNull Places.Name to, @Schema(description = "Where and when this passenger gets on") @NotNull StopView pickup,
            @NotNull StopView dropoff, @NotNull Integer seats, @NotNull Integer freeSeats,
            @Schema(description = "Empty when single seats are not for sale") BigDecimal seatPrice,
            @Schema(description = "Empty when the whole van is not for sale, or not any more") BigDecimal wholeVehiclePrice,
            @Schema(description = "What comes back after cancelling") @NotNull List<Pricing.Step> refundSteps,
            @Schema(description = "Empty when nobody has rated the company yet") CompanyRatings.Rating rating) {}

    @Schema(name = "TripSeatState")
    enum SeatState { AVAILABLE, HELD, BOOKED, BLOCKED }

    @Schema(name = "TripSeat")
    record SeatView(
            @NotNull Integer seatNo, @NotNull String label, @NotNull Integer row, @NotNull Integer column, @NotNull Boolean ladies,
            @NotNull SeatState state) {}

    /** What the company and the admin see. Nothing about who sits there. */
    @Schema(name = "TripSeats")
    record SeatsView(
            @NotNull Integer totalSeats, @Schema(description = "For sale or sold") @NotNull Integer seats, @NotNull Integer notForSale, @NotNull Integer booked,
            @Schema(description = "Somebody is paying for them") @NotNull Integer held, @NotNull Integer free, @NotNull Boolean ownSeats,
            @Schema(description = "Whether the company can still change which seats are for sale") @NotNull Boolean canChange, @NotNull List<SeatView> places) {}

    @Schema(name = "TripSeatsChange")
    record SeatsChange(
            @NotNull Instant at, @Schema(description = "Missing when nobody is known") String by,
            @Schema(description = "Whether passengers could already book the trip") @NotNull Boolean onSale,
            @Schema(description = "Missing when the trip was written with its own seats") List<String> before, @NotNull List<String> after) {}

    @Schema(name = "AdminTrip")
    record AdminTrip(
            @NotNull UUID id, @NotNull String reference, @NotNull Product product, @NotNull Status status, @NotNull String company, @NotNull VehicleView vehicle,
            @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer totalSeats,
            @Schema(description = "For sale or sold") @NotNull Integer seats, @NotNull Integer notForSale, @NotNull Integer booked, @NotNull Integer held,
            @NotNull Integer free, @NotNull Boolean ownSeats) {}

    @Schema(name = "AdminTripSeats")
    record AdminTripSeats(@NotNull AdminTrip trip, @NotNull SeatsView seats, @NotNull List<SeatsChange> changes) {}

    @Schema(name = "TripOfferDetail")
    record OfferDetail(@NotNull Offer offer, @NotNull List<StopView> stops, String description, @NotNull List<SeatView> seats) {}
}
