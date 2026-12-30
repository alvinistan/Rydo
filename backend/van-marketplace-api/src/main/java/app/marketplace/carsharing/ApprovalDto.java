package app.marketplace.carsharing;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** What the approval endpoints send and accept. */
final class ApprovalDto {

    private ApprovalDto() {}

    @Schema(name = "CarSharingApprovalKind", enumAsRef = true)
    enum Kind { LEGAL, INSURANCE }

    @Schema(name = "CarSharingApprovalState", enumAsRef = true)
    enum State { PLANNED, VALID, EXPIRED, ENDED }

    @Schema(name = "CarSharingStatus")
    record StatusView(
            @Schema(description = "While false, nobody can search, publish or book. Car owners can already register.")
            @NotNull Boolean open) {}

    @Schema(name = "CarSharingOpening")
    record OpeningView(
            @NotNull Boolean open,
            @Schema(description = "Both approvals are valid today, so an admin can open Car Sharing.") @NotNull Boolean approved,
            @Schema(description = "Newest first, with the ended ones.") @NotNull List<ApprovalView> approvals) {}

    @Schema(name = "CarSharingApproval")
    record ApprovalView(
            @NotNull UUID id, @NotNull Kind kind, @NotNull State state,
            @NotNull String approvedBy, @NotNull String document, @NotNull LocalDate validFrom,
            @NotNull LocalDate validUntil, @NotNull Instant recordedAt, Instant endedAt, String endReason) {
        static ApprovalView of(Approval a, LocalDate today) {
            return new ApprovalView(a.id, a.kind, a.stateOn(today), a.approvedBy, a.document,
                    a.validFrom, a.validUntil, a.createdAt, a.endedAt, a.endReason);
        }
    }

    @Schema(name = "CarSharingApprovalInput")
    record ApprovalInput(
            @NotNull Kind kind,
            @Schema(description = "The lawyer, authority or insurance company.")
            @NotBlank @Size(min = 3, max = 200) String approvedBy,
            @Schema(description = "Which signed document says so and where it is kept.")
            @NotBlank @Size(min = 10, max = 500) String document,
            @NotNull LocalDate validFrom,
            @Schema(description = "The last day it counts.") @NotNull LocalDate validUntil) {}

    @Schema(name = "CarSharingApprovalEnd")
    record EndInput(@NotBlank @Size(min = 3, max = 500) String reason) {}

    @Schema(name = "CarSharingOpeningInput")
    record OpeningInput(@NotNull Boolean open) {}
}
