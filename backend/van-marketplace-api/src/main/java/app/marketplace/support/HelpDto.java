package app.marketplace.support;

import app.marketplace.locations.Places;
import app.marketplace.refunds.Complaints;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class HelpDto {

    private HelpDto() {}

    @Schema(name = "HelpSide", enumAsRef = true)
    enum Side { PASSENGER, DRIVER, CAR_OWNER }

    @Schema(name = "HelpTopic", enumAsRef = true)
    enum Topic { EMERGENCY, BOOKING, PAYMENT, DRIVER_OR_VAN, LOST_ITEM, OTHER, BREAKDOWN, LATE, ROAD_CLOSED, CANNOT_DRIVE, UNSAFE_DRIVING, RUDE, DIFFERENT_CAR, MORE_MONEY }

    @Schema(name = "HelpStatus", enumAsRef = true, description = "OPEN waits for the team, ANSWERED for the person")
    enum Status { OPEN, ANSWERED, CLOSED }

    @Schema(name = "HelpInput", description = "From a passenger with or without a booking, or from the driver of a trip, or about the other person of a booking of a shared car")
    record Input(
            @NotNull Topic topic, UUID bookingId, UUID tripId, UUID carBookingId,
            @Size(max = 2000) @Schema(description = "A driver can leave it out") String text) {}

    @Schema(name = "EmergencyInput")
    record EmergencyInput(UUID bookingId, UUID tripId, UUID carBookingId, @Schema(description = "From the owner of a shared car") UUID carTripId) {}

    @Schema(name = "HelpMessageInput")
    record MessageInput(@NotBlank @Size(max = 2000) String text) {}

    @Schema(name = "HelpReader", enumAsRef = true, description = "PERSON who asked, BOTH also the company of the trip, or TEAM for a note that only the team sees")
    enum Reader { PERSON, BOTH, TEAM }

    @Schema(name = "HelpAnswerInput")
    record AnswerInput(@NotBlank @Size(max = 2000) String text, @NotNull Reader to) {}

    @Schema(name = "ComplaintInput")
    record ComplaintInput(
            @NotNull @DecimalMin("1") @Digits(integer = 10, fraction = 2) BigDecimal amount,
            @Schema(description = "Who pays for it") @NotNull Complaints.Payer payer) {}

    @Schema(name = "Complaint", description = "What can go back of the price of the booking, or what was decided")
    record Complaint(
            @NotNull Complaints.State state, @NotNull BigDecimal paid, @Schema(description = "Went back already") @NotNull BigDecimal back,
            @Schema(description = "The most that can go back now") @NotNull BigDecimal left, @Schema(description = "Decided in this conversation") BigDecimal decided,
            Complaints.Payer payer) {}

    @Schema(name = "CompanyCase", description = "What the company sees of a complaint: what the team wrote to it, and its own answers")
    record CompanyCase(
            @NotNull UUID id, @NotNull String reference, @NotNull Status status, String bookingReference, @NotNull UUID tripId, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull String registrationNumber, @NotNull List<Message> messages) {}

    @Schema(name = "HelpMessage")
    record Message(@NotNull Boolean staff, @NotNull String text, @NotNull Instant at) {}

    @Schema(name = "HelpTicket")
    record Ticket(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, UUID bookingId, UUID tripId,
            UUID carBookingId, UUID carTripId, @NotNull Instant createdAt, @NotNull List<Message> messages) {}

    @Schema(name = "HelpTrip", description = "The company of a shared car is its owner")
    record Trip(
            @NotNull UUID id, @NotNull String status, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull String company,
            String companyPhone, @NotNull String vehicle, @NotNull String registrationNumber, String driver) {}

    @Schema(name = "HelpNote")
    record Note(
            @NotNull String author, @NotNull Boolean staff, @NotNull Boolean internal, @Schema(description = "Written to the company too, or by it") @NotNull Boolean company,
            @NotNull String text, @NotNull Instant at) {}

    /** @param reports how many reports there are about this person, with this one */
    @Schema(name = "HelpAbout")
    record About(
            @NotNull String name, String phone, @NotNull Integer reports,
            @Schema(description = "Where the team can suspend this person. Only for somebody who shares a car") UUID carOwnerId) {}

    @Schema(name = "HelpCase", description = "A ticket as the team sees it")
    record Case(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, @NotNull Instant createdAt,
            String name, String phone, String bookingReference,
            @NotNull @Schema(description = "A shared car, not a van") Boolean carSharing, About about, Trip trip,
            @Schema(description = "Only for what a passenger writes about a booking") Complaint complaint, @NotNull List<Note> messages,
            @Schema(description = "When somebody of the team took the emergency. Until then it rings") Instant takenAt, String takenBy) {}

    @Schema(name = "ReportedPerson")
    record ReportedPerson(
            @NotNull UUID userId, @NotNull @Schema(description = "CAR_OWNER or PASSENGER") Side role, @Schema(description = "Empty when there is no name") @NotNull String name,
            String phone, @NotNull Integer reports, @Schema(description = "Of the reports") @NotNull Integer waiting, @NotNull Instant lastAt, @NotNull UUID lastReportId,
            @NotNull List<Topic> topics, @NotNull Integer warnings, @Schema(description = "Where a car owner is suspended") UUID carOwnerId,
            @Schema(description = "A suspended car owner, or a passenger who cannot book") @NotNull Boolean blocked, String blockedReason) {}

    @Schema(name = "WarningInput")
    record WarningInput(@Schema(description = "CAR_OWNER or PASSENGER") @NotNull Side role, @NotBlank @Size(max = 500) String text) {}

    @Schema(name = "BlockPassengerInput")
    record ReasonInput(@NotBlank @Size(max = 500) String reason) {}

    @Schema(name = "HelpCaseRow")
    record CaseRow(
            @NotNull UUID id, @NotNull String reference, @NotNull Side side, @NotNull Topic topic, @NotNull Status status, @NotNull Instant createdAt,
            @NotNull Instant updatedAt, @NotNull Boolean carSharing, String name, String text,
            @Schema(description = "When somebody of the team took the emergency. Until then it rings") Instant takenAt, String takenBy) {}

    @Schema(name = "HelpVanPlace", description = "Where the van or shared car was last. Each look is written to the audit log")
    record VanPlace(Double latitude, Double longitude, Instant at) {}
}
