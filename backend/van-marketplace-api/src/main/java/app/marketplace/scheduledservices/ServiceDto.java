package app.marketplace.scheduledservices;

import app.marketplace.locations.Places;
import app.marketplace.trips.PlannedTrips;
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
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

final class ServiceDto {

    private ServiceDto() {}

    @Schema(name = "ServiceStatus")
    enum Status { DRAFT, ACTIVE, PAUSED, ENDED }

    @Schema(name = "ServiceStopInput")
    record StopInput(
            @NotNull UUID placeId, @Schema(description = "People get on here. Otherwise they get off") @NotNull Boolean pickup,
            @Schema(description = "After the departure") @NotNull @Min(0) @Max(2160) Integer minutes) {}

    /** What can change later. The route cannot: another route is another service. */
    @Schema(name = "ServicePlan")
    record PlanInput(
            @Schema(description = "1 is Monday, 7 is Sunday") @NotEmpty @Size(max = 7) List<@NotNull @Min(1) @Max(7) Integer> weekdays,
            @NotNull LocalDate startsOn, @Schema(description = "Empty: until the service is ended") LocalDate endsOn,
            @Schema(description = "Time of day in Sri Lanka", example = "23:00") @NotNull @Pattern(regexp = "([01]\\d|2[0-3]):[0-5]\\d") String leaves,
            @Schema(description = "Until the arrival. Empty: the estimate for the road") @Min(1) @Max(2160) Integer minutes,
            @NotNull UUID vehicleId, @NotNull @DecimalMin("1") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal seatPrice,
            @Schema(description = "Passengers of other companies may be moved to these trips") @NotNull Boolean acceptsTransfers,
            @NotNull @Size(max = 20) List<@Valid @NotNull StopInput> stops) {}

    @Schema(name = "NewService")
    record NewService(@NotNull UUID fromId, @NotNull UUID toId, @NotNull @Valid PlanInput plan) {}

    @Schema(name = "ServiceStop")
    record StopView(@NotNull Places.Name place, @NotNull Boolean pickup, @NotNull Integer minutes) {}

    @Schema(name = "ServiceDay")
    record DayView(
            @NotNull LocalDate date, @Schema(description = "Empty while there is no trip on this day") UUID tripId,
            @Schema(description = "Status of the trip") String status, @NotNull Integer seats, @NotNull Integer seatsBooked,
            @Schema(description = "False when the day still follows an earlier plan, because somebody has booked") @NotNull Boolean asPlanned,
            @Schema(description = "Why there is no trip on this day") PlannedTrips.Problem problem) {}

    @Schema(name = "Service")
    record View(
            @NotNull UUID id, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Status status, @NotNull List<Integer> weekdays,
            @NotNull LocalDate startsOn, LocalDate endsOn, @NotNull String leaves, @NotNull Integer minutes, @NotNull UUID vehicleId,
            @NotNull String vehicleNumber, @NotNull BigDecimal seatPrice, @NotNull Boolean acceptsTransfers, @NotNull List<StopView> stops,
            @Schema(description = "From today on, as far ahead as seats are sold") @NotNull List<DayView> days) {}
}
