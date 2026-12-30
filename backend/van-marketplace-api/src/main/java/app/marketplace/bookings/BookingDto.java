package app.marketplace.bookings;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class BookingDto {

    private BookingDto() {}

    @Schema(name = "BookingStatus")
    enum Status { PENDING_PAYMENT, CONFIRMED, COMPLETED, CANCELLED, EXPIRED, NO_SHOW }

    @Schema(name = "BookingPassengerInput")
    record PassengerInput(
            @NotNull @Min(1) Integer seatNo, @NotBlank @Size(max = 100) String fullName,
            @Schema(description = "With the country, such as +94775550142") @NotNull @Pattern(regexp = "\\+[1-9]\\d{7,14}") String phone,
            @Schema(description = "Needed only for a seat that is kept for women") @NotNull Boolean woman) {}

    @Schema(name = "SeatBookingInput")
    record SeatInput(
            @NotNull UUID tripId, @NotNull UUID pickupStopId, @NotNull UUID dropoffStopId,
            @Schema(description = "One for each seat") @NotEmpty @Size(max = 20) List<@Valid @NotNull PassengerInput> passengers,
            @Schema(description = "The version of the notice that the van may change, which the passenger accepted") @NotBlank @Size(max = 20)
            String transferNotice) {}

    @Schema(name = "BookingStop")
    record StopView(@NotNull Places.Name place, @NotNull Instant at) {}

    @Schema(name = "BookingPassenger")
    record PassengerView(@NotNull Integer seatNo, @NotNull String seat, @NotNull String fullName, String phone) {}

    @Schema(name = "Booking")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull Status status, @NotNull UUID tripId, @NotNull String product, @NotNull String company,
            @NotNull String vehicle, @Schema(description = "Only for a confirmed booking") String registrationNumber,
            @Schema(description = "Only for a confirmed booking") String driver, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull StopView pickup, @NotNull StopView dropoff,
            @NotNull List<PassengerView> passengers, @NotNull BigDecimal seatPrice, @NotNull BigDecimal fare,
            @Schema(description = "Until when the seats are kept for the payment") Instant heldUntil, @NotNull Integer freeCancellationHours,
            @NotNull BigDecimal lateRefundPercent, @NotNull Instant createdAt) {}

    @Schema(name = "TripPassenger")
    record TripPassenger(
            @NotNull String booking, @NotNull String seat, @NotNull String fullName, String phone, @NotNull StopView pickup, @NotNull StopView dropoff,
            @NotNull BigDecimal fare) {}
}
