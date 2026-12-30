package app.marketplace.carsharing;

import app.marketplace.carsharing.PricingApprovalDto.ApprovalInput;
import app.marketplace.carsharing.PricingApprovalDto.ApprovalView;
import app.marketplace.carsharing.PricingApprovalDto.ApprovalsView;
import app.marketplace.carsharing.PricingApprovalDto.EndInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/car-sharing/approvals")
@Tag(name = "Car Sharing, admin")
class AdminPricingApprovalController {

    private final PricingApprovals approvals;

    AdminPricingApprovalController(PricingApprovals approvals) {
        this.approvals = approvals;
    }

    @GetMapping
    @Operation(operationId = "listPricingApprovals", summary = "Legal and insurance approvals, also the ended ones")
    ApprovalsView everything() {
        return approvals.everything();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "recordPricingApproval", summary = "Record a legal or an insurance approval")
    ApprovalView add(@Valid @RequestBody ApprovalInput input) {
        return approvals.add(input);
    }

    @PostMapping("/{id}/end")
    @Operation(operationId = "endPricingApproval", summary = "End an approval now. It stays in the history")
    ApprovalView end(@PathVariable UUID id, @Valid @RequestBody EndInput input) {
        return approvals.end(id, input.reason());
    }
}
