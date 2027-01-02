package app.marketplace.bookings;

import app.marketplace.common.Gender;
import app.marketplace.locations.Places;
import app.marketplace.pricing.Pricing;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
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
            @Schema(description = "A seat that is kept for women needs FEMALE") @NotNull Gender gender) {}

    @Schema(name = "SeatBookingInput")
    record SeatInput(
            @NotNull UUID tripId, @NotNull UUID pickupStopId, @NotNull UUID dropoffStopId,
            @Schema(description = "One for each seat") @NotEmpty @Size(max = 20) List<@Valid @NotNull PassengerInput> passengers) {}

    @Schema(name = "BookingPaymentMethod", description = "CASH: the passenger pays the driver on the trip")
    enum PaymentMethod { ONLINE, CASH }

    @Schema(name = "BookingType")
    enum Type { SEAT, WHOLE_VEHICLE }

    @Schema(name = "VanBookingInput")
    record VanInput(
            @NotNull UUID tripId, @NotNull UUID pickupStopId, @NotNull UUID dropoffStopId, @NotNull @Min(1) @Max(100) Integer passengers,
            @Schema(description = "The person whom the driver can call") @NotBlank @Size(max = 100) String fullName,
            @Schema(description = "With the country, such as +94775550142") @NotNull @Pattern(regexp = "\\+[1-9]\\d{7,14}") String phone,
            @Schema(description = "How many of the passengers are women. Missing when it is not stated") @Min(0) Integer women, @Min(0) Integer men) {}

    @Schema(name = "BookingStop")
    record StopView(@NotNull Places.Name place, @NotNull Instant at) {}

    @Schema(name = "BookingPassenger")
    record PassengerView(Integer seatNo, @Schema(description = "Empty for the contact person of a whole van") String seat, @NotNull String fullName, String phone) {}

    @Schema(name = "BookingCancellation", description = "What a passenger who cancels now gets back. Nothing to pay and nothing back when the driver was to be paid")
    record Cancellation(@NotNull BigDecimal refund, @NotNull BigDecimal fee, 
            @Schema(description = "The part of the price that comes back") @NotNull BigDecimal percent,
            @Schema(description = "Until when this part comes back") @NotNull Instant until) {}

    @Schema(name = "BookingCancellationInput")
    record CancelInput(@Schema(description = "For a paid booking: the refund that the passenger was shown") BigDecimal refund) {}

    @Schema(name = "Booking")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull Type type, @NotNull Status status, @NotNull UUID tripId, @NotNull String product, @NotNull String company,
            @NotNull String vehicle, @Schema(description = "Only for a confirmed booking") String registrationNumber,
            @Schema(description = "Only for a confirmed booking") String driver, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull StopView pickup, @NotNull StopView dropoff,
            @NotNull List<PassengerView> passengers, @NotNull Integer passengerCount,
            @Schema(description = "Empty for a whole van") BigDecimal seatPrice, @NotNull BigDecimal fare, @NotNull PaymentMethod paymentMethod,
            @Schema(description = "Whether this booking can still be confirmed without paying online, because the passenger pays the driver") @NotNull Boolean cashPossible,
            @Schema(description = "Until when the seats are kept for the payment") Instant heldUntil, @NotNull List<Pricing.Step> refundSteps,
            @Schema(description = "Only while a paid booking can still be cancelled") Cancellation cancellation, @NotNull Instant createdAt,
            @Schema(description = "Only when the company or an admin moved this booking to another trip") TransferDto.Move move,
            @Schema(description = "Only for paid seats before the departure") ChangeDto.Options options,
            @Schema(description = "What is still to pay, as long as the seats are held for the payment") BigDecimal due,
            @Schema(description = "What an earlier booking or a held ticket already paid of the price") BigDecimal credit,
            @Schema(description = "The earlier booking that this one takes the place of") ChangeDto.Link replaces,
            @Schema(description = "The booking that took the place of this one") ChangeDto.Link replacedBy,
            @Schema(description = "Set when the passenger held this ticket for another date") ChangeDto.Hold ticketHold) {}

    @Schema(name = "TripPassenger", description = "Before the passenger details are released, there is no name, phone, pickup and dropoff")
    record TripPassenger(
            @NotNull String booking, @Schema(description = "Empty for the contact person of a whole van") String seat, @NotNull Integer people,
            String fullName, String phone, StopView pickup, StopView dropoff,
            @Schema(description = "The price of this seat or van. Empty for a passenger who was moved here from another trip") BigDecimal fare,
            @Schema(description = "The passenger pays the driver") @NotNull Boolean cash, @Schema(description = "Nobody of this booking came") @NotNull Boolean missed,
            @Schema(description = "What the company gets, after the commission") @NotNull BigDecimal companyGets,
            @Schema(description = "The answer of a passenger who was moved here") TransferDto.Answer moved,
            @Schema(description = "Until when a moved passenger can still refuse") Instant answerBy) {}

    @Schema(name = "DriverPassenger", description = "Before the passenger details are released, there is no name, phone, pickup and dropoff")
    record DriverPassenger(
            @NotNull String booking, @Schema(description = "Empty for the contact person of a whole van") String seat, @NotNull Integer people,
            String fullName, @Schema(description = "Empty when the trip is over") String phone, StopView pickup, StopView dropoff) {}
}
