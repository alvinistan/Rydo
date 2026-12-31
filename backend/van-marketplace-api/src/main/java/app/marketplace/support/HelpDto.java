package app.marketplace.support;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class HelpDto {

    private HelpDto() {}

    @Schema(name = "HelpSide", enumAsRef = true)
    enum Side { PASSENGER, DRIVER }

    @Schema(name = "HelpTopic", enumAsRef = true)
    enum Topic { EMERGENCY, BOOKING, PAYMENT, DRIVER_OR_VAN, LOST_ITEM, OTHER, BREAKDOWN, LATE, ROAD_CLOSED, CANNOT_DRIVE }

    @Schema(name = "HelpStatus", enumAsRef = true, description = "OPEN waits for the team, ANSWERED for the person")
    enum Status { OPEN, ANSWERED, CLOSED }

    @Schema(name = "HelpInput", description = "From a passenger with or without a booking, or from the driver of a trip")
    record Input(
            @NotNull Topic topic, UUID bookingId, UUID tripId,
            @Size(max = 2000) @Schema(description = "A driver can leave it out") String text) {}

    @Schema(name = "EmergencyInput")
    record EmergencyInput(UUID bookingId, UUID tripId) {}

    @Schema(name = "HelpMessageInput")
    record MessageInput(@NotBlank @Size(max = 2000) String text) {}

    @Schema(name = "HelpAnswerInput")
    record AnswerInput(@NotBlank @Size(max = 2000) String text, @NotNull @Schema(description = "A note that only the team sees") Boolean internal) {}

    @Schema(name = "HelpMessage")
    record Message(@NotNull Boolean staff, @NotNull String text, @NotNull Instant at) {}

    @Schema(name = "HelpTicket")
    record Ticket(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, UUID bookingId, UUID tripId,
            @NotNull Instant createdAt, @NotNull List<Message> messages) {}

    @Schema(name = "HelpTrip")
    record Trip(
            @NotNull UUID id, @NotNull String status, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull String company,
            String companyPhone, @NotNull String vehicle, @NotNull String registrationNumber, String driver) {}

    @Schema(name = "HelpNote")
    record Note(@NotNull String author, @NotNull Boolean staff, @NotNull Boolean internal, @NotNull String text, @NotNull Instant at) {}

    @Schema(name = "HelpCase", description = "A ticket as the team sees it")
    record Case(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, @NotNull Instant createdAt,
            String name, String phone, String bookingReference, Trip trip, @NotNull List<Note> messages) {}

    @Schema(name = "HelpCaseRow")
    record CaseRow(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, @NotNull Instant createdAt,
            @NotNull Instant updatedAt, String name, String text) {}

    @Schema(name = "HelpVanPlace", description = "Where the van was last. Each look is written to the audit log")
    record VanPlace(Double latitude, Double longitude, Instant at) {}
}
