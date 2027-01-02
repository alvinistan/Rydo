package app.marketplace.drivers;

import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.files.DocumentView;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Future;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;

final class DriverDto {

    private DriverDto() {}

    @Schema(name = "DriverDocumentType")
    enum DocumentType { LICENCE_FRONT, LICENCE_BACK, PHOTO, OTHER }

    @Schema(name = "DriverInvitation")
    record Invitation(
            @NotBlank @Size(max = 100) String fullName,
            @Schema(example = "+94771234567") @NotNull @Pattern(regexp = "\\+947[0-9]{8}") String phone) {}

    /** What the company sees. The papers themselves belong to the driver. */
    @Schema(name = "Driver")
    record OwnerView(
            @NotNull UUID id, @NotNull String fullName, @NotNull String phone,
            @Schema(description = "The person has signed in with this number") @NotNull Boolean joined,
            @Schema(description = "The owner drives") @NotNull Boolean self,
            @NotNull String verificationStatus, @NotNull DriverState state, LocalDate licenceExpiresOn,
            @Schema(description = "May be put on a trip that is sold today") @NotNull Boolean canDrive, @NotNull List<Leave> leave) {}

    @Schema(name = "DriverLeave")
    record Leave(@NotNull UUID id, @NotNull LocalDate from, @NotNull LocalDate to, String reason) {}

    @Schema(name = "DriverLeaveInput", description = "Both days are included")
    record LeaveInput(@NotNull LocalDate from, @NotNull LocalDate to, @Size(max = 200) String reason) {}

    @Schema(name = "DriverProfileInput")
    record ProfileInput(
            @NotBlank @Size(max = 100) String fullName,
            @Schema(example = "B1234567") @NotNull @Pattern(regexp = "[A-Z0-9]{5,15}") String licenceNumber) {}

    @Schema(name = "DriverProfile")
    record Profile(
            @NotNull UUID id, @NotNull String company, @Schema(description = "False until the driver has sent their details once") @NotNull Boolean joined,
            @NotNull String fullName, @NotNull String phone, String licenceNumber, String licenceClass, LocalDate licenceExpiresOn,
            @NotNull String verificationStatus, @NotNull DriverState state, @Schema(description = "What the last check said") String message,
            @NotNull List<DocumentView> documents, @Schema(description = "Papers that are still needed") @NotNull Set<String> missing,
            @NotNull List<Leave> leave) {}

    @Schema(name = "DriverSummary")
    record Summary(
            @NotNull UUID id, @NotNull String fullName, @NotNull String company, @NotNull String verificationStatus, @NotNull DriverState state,
            LocalDate licenceExpiresOn, @Schema(description = "New papers of an approved driver") @NotNull Boolean renewal, Instant submittedAt,
            @NotNull UUID companyId) {}

    @Schema(name = "DriverCheck")
    record Detail(
            @NotNull UUID id, @NotNull UUID companyId, @NotNull String company, @NotNull String fullName, @NotNull String phone,
            String licenceNumber, String licenceClass, LocalDate licenceExpiresOn, @NotNull String verificationStatus, @NotNull DriverState state,
            @NotNull Boolean renewal, Instant submittedAt, @NotNull List<DocumentView> documents, @NotNull List<HistoryEntry> history) {}

    @Schema(name = "DriverDecision")
    enum Decision { APPROVE, MORE_INFO, REJECT, SUSPEND, RESTORE }

    @Schema(name = "DriverDecisionInput")
    record DecisionInput(
            @NotNull Decision decision, @Schema(description = "Sent to the driver. Needed for all but APPROVE and RESTORE") @Size(max = 500) String message,
            @Schema(description = "For APPROVE: the classes printed on the licence") @Size(max = 60) String licenceClass,
            @Schema(description = "For APPROVE: the date printed on the licence") @Future LocalDate licenceExpiresOn,
            @Schema(description = "Papers that the admin has looked at and accepts") List<@NotNull UUID> acceptedDocuments,
            @Schema(description = "Papers that must be sent again") List<@NotNull UUID> refusedDocuments) {}
}
