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
final class PricingApprovalDto {

    private PricingApprovalDto() {}

    @Schema(name = "CarSharingPricingMethod", enumAsRef = true)
    enum PricingMethod { COST_SHARING, FIXED_PRICE }

    @Schema(name = "PricingApprovalKind", enumAsRef = true)
    enum Kind { LEGAL, INSURANCE }

    @Schema(name = "PricingApprovalState", enumAsRef = true)
    enum State { PLANNED, VALID, EXPIRED, ENDED }

    @Schema(name = "CarSharingStatus")
    record StatusView(
            @Schema(description = "False while no way of charging is approved. Then nobody can search, publish or book.")
            @NotNull Boolean open,
            @NotNull List<PricingMethod> pricingMethods) {}

    @Schema(name = "PricingApprovals")
    record ApprovalsView(
            @Schema(description = "The ways of charging that have both approvals today.")
            @NotNull List<PricingMethod> openMethods,
            @Schema(description = "Newest first, with the ended ones.") @NotNull List<ApprovalView> approvals) {}

    @Schema(name = "PricingApproval")
    record ApprovalView(
            @NotNull UUID id, @NotNull PricingMethod pricingMethod, @NotNull Kind kind, @NotNull State state,
            @NotNull String approvedBy, @NotNull String document, @NotNull LocalDate validFrom,
            @NotNull LocalDate validUntil, @NotNull Instant recordedAt, Instant endedAt, String endReason) {
        static ApprovalView of(PricingApproval a, LocalDate today) {
            return new ApprovalView(a.id, a.pricingMethod, a.kind, a.stateOn(today), a.approvedBy, a.document,
                    a.validFrom, a.validUntil, a.createdAt, a.endedAt, a.endReason);
        }
    }

    @Schema(name = "PricingApprovalInput")
    record ApprovalInput(
            @NotNull PricingMethod pricingMethod,
            @NotNull Kind kind,
            @Schema(description = "The lawyer, authority or insurance company.")
            @NotBlank @Size(min = 3, max = 200) String approvedBy,
            @Schema(description = "Which signed document says so and where it is kept.")
            @NotBlank @Size(min = 10, max = 500) String document,
            @NotNull LocalDate validFrom,
            @Schema(description = "The last day it counts.") @NotNull LocalDate validUntil) {}

    @Schema(name = "PricingApprovalEnd")
    record EndInput(@NotBlank @Size(min = 3, max = 500) String reason) {}
}
