package app.marketplace.carsharing;

import app.marketplace.common.Checks.HistoryEntry;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Shapes of the registration for Car Sharing and its checks. */
final class CarOwnerDto {

    private CarOwnerDto() {}

    @Schema(name = "CarSharingCheckStatus", description = "DRAFT: not sent yet")
    enum CheckStatus { DRAFT, PENDING, MORE_INFO, VERIFIED, REJECTED, SUSPENDED }

    @Schema(name = "EmergencyContactInput")
    record ContactInput(@Schema(example = "+94771234567") @NotNull @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone) {}

    @Schema(name = "SharedCar")
    record CarView(
            @NotNull UUID vehicleId, @NotNull CheckStatus status, @Schema(description = "What the last check said") String message,
            @Schema(description = "Passenger seats that may be offered on a trip") Integer maxSharedSeats) {}

    @Schema(name = "CarOwner", description = "What Car Sharing adds to the company, its driver and its vehicles")
    record OwnerView(
            @NotNull CheckStatus status, @Schema(description = "What the last check said") String message, String emergencyPhone,
            @Schema(description = "Cars that were sent for a check") @NotNull List<CarView> cars) {}

    // ---- for admins

    @Schema(name = "CarOwnerSummary")
    record OwnerSummary(@NotNull UUID id, @NotNull String name, @NotNull CheckStatus status, @NotNull Instant submittedAt) {}

    @Schema(name = "SharedCarSummary")
    record CarSummary(
            @NotNull UUID id, @NotNull String title, @NotNull String registrationNumber, @NotNull String owner, @NotNull CheckStatus status,
            @NotNull Instant submittedAt) {}

    @Schema(name = "CarOwnerCheck")
    record OwnerCheck(
            @NotNull UUID id, @NotNull String name, @NotNull CheckStatus status, @NotNull Instant submittedAt,
            @Schema(description = "State of the check of the person") @NotNull String identityStatus,
            @Schema(description = "The owner as a driver. Missing when the owner has not registered as one") UUID driverId, String licenceStatus,
            @Schema(description = "Missing without a bank account") UUID bankAccountId, String bankAccountStatus, @NotNull List<CarSummary> cars,
            @NotNull List<HistoryEntry> history) {}

    @Schema(name = "SharedCarCheck")
    record CarCheck(
            @NotNull UUID id, @NotNull UUID ownerId, @NotNull String owner, @NotNull CheckStatus ownerStatus, @NotNull String title,
            @NotNull String registrationNumber, @NotNull CheckStatus status, @NotNull Instant submittedAt,
            @Schema(description = "State of the normal check of the vehicle") @NotNull String vehicleStatus,
            @Schema(description = "Passenger seats confirmed in that check") Integer verifiedSeats, Integer maxSharedSeats,
            @NotNull List<HistoryEntry> history) {}

    @Schema(name = "CarSharingDecision")
    enum Decision { APPROVE, MORE_INFO, REJECT, SUSPEND, RESTORE }

    @Schema(name = "CarOwnerDecisionInput")
    record OwnerDecision(
            @NotNull Decision decision, @Schema(description = "Sent to the owner. Needed for all but APPROVE and RESTORE") @Size(max = 500) String message) {}

    @Schema(name = "SharedCarDecisionInput")
    record CarDecision(
            @NotNull Decision decision, @Schema(description = "Sent to the owner. Needed for all but APPROVE and RESTORE") @Size(max = 500) String message,
            @Schema(description = "For APPROVE: passenger seats that may be offered on a trip") @Min(1) @Max(60) Integer maxSharedSeats) {}
}
