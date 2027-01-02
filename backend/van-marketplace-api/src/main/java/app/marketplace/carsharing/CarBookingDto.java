package app.marketplace.carsharing;

import app.marketplace.common.Gender;
import app.marketplace.locations.Places;
import app.marketplace.pricing.Pricing;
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

final class CarBookingDto {

    private CarBookingDto() {}

    @Schema(name = "CarBookingStatus")
    enum Status { PENDING_PAYMENT, CONFIRMED, COMPLETED, CANCELLED, EXPIRED, NO_SHOW }

    @Schema(name = "CarTicketStatus")
    enum TicketStatus { ISSUED, BOARDED, CANCELLED }

    @Schema(name = "CarBookingPassengerInput")
    record PassengerInput(
            @NotNull @Min(1) Integer seatNo, @NotBlank @Size(max = 100) String fullName,
            @Schema(description = "With the country, such as +94775550142") @NotNull @Pattern(regexp = "\\+[1-9]\\d{7,14}") String phone,
            @NotNull Gender gender) {}

    @Schema(name = "CarBookingInput")
    record Input(
            @NotNull UUID tripId, @NotNull UUID pickupStopId, @NotNull UUID dropoffStopId,
            @Schema(description = "The price for a seat that the passenger saw. It never sets the price: a booking is refused when this is not the published one") @NotNull BigDecimal seatPrice,
            @Schema(description = "One for each seat") @NotEmpty @Size(max = 20) List<@Valid @NotNull PassengerInput> passengers) {}

    @Schema(name = "CarBookingStop")
    record StopView(@NotNull UUID id, @NotNull Places.Name place, @NotNull Instant at) {}

    @Schema(name = "CarBookingPassenger")
    record PassengerView(@NotNull Integer seatNo, @NotNull String seat, @NotNull String fullName, String phone) {}

    @Schema(name = "CarTicket", description = "One for all seats of the booking")
    record TicketView(@Schema(description = "The text of the QR code") @NotNull String qr, @NotNull TicketStatus status) {}

    @Schema(name = "CarBookingCancellation", description = "What a passenger who cancels now gets back")
    record Cancellation(
            @NotNull BigDecimal refund, @Schema(description = "What the passenger does not get back") @NotNull BigDecimal fee, 
            @Schema(description = "The part of the price that comes back") @NotNull BigDecimal percent,
            @Schema(description = "Until when this part comes back") @NotNull Instant until) {}

    @Schema(name = "CarBookingCancellationInput")
    record CancelInput(@Schema(description = "For a paid booking: the refund that the passenger was shown") BigDecimal refund) {}

    @Schema(name = "CarBooking")
    record View(
            @NotNull UUID id, @NotNull String reference, @NotNull Status status, @NotNull UUID tripId, @NotNull String car,
            @Schema(description = "Only for a paid booking") String registrationNumber, @NotNull String owner,
            @Schema(description = "Only for a paid booking, until the trip is over") String ownerPhone, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull StopView pickup, @NotNull StopView dropoff,
            @NotNull List<PassengerView> passengers, @NotNull BigDecimal seatPrice, @NotNull BigDecimal fare,
            @Schema(description = "Service fee of the platform") @NotNull BigDecimal fee, @NotNull BigDecimal total,
            @Schema(description = "Until when the seats are kept for the payment") Instant heldUntil, @NotNull List<Pricing.Step> refundSteps, @Schema(description = "Only for a paid booking") TicketView ticket,
            @Schema(description = "Only while a paid booking can still be cancelled") Cancellation cancellation, @NotNull Instant createdAt,
            @Schema(description = "Until when the passenger can rate the owner. Missing before the trip has ended, and when it is done or too late") Instant rateUntil) {}

    @Schema(name = "CarTripPassenger", description = "Before the passenger details are released, there is no name, phone, pickup and dropoff")
    record TripPassenger(
            @NotNull UUID bookingId, @NotNull String booking, @NotNull String seat, String fullName,
            @Schema(description = "Until the trip is over") String phone, StopView pickup, StopView dropoff, @NotNull BigDecimal seatPrice,
            @NotNull Presence presence) {}

    @Schema(name = "BlockedPerson")
    record BlockedPerson(@NotNull UUID id, @NotNull String name) {}

    @Schema(name = "EmergencyContact")
    record EmergencyContact(String phone) {}

    @Schema(name = "CarPassengerPresence")
    enum Presence { EXPECTED, ON_BOARD, TRAVELLED, ABSENT }

    /** @param code what the QR code of the ticket says */
    @Schema(name = "CarTicketCheck")
    record TicketInput(@NotBlank @Size(max = 200) String code) {}
}
