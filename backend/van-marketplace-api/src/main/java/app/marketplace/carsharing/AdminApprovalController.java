package app.marketplace.carsharing;

import app.marketplace.carsharing.ApprovalDto.ApprovalInput;
import app.marketplace.carsharing.ApprovalDto.ApprovalView;
import app.marketplace.carsharing.ApprovalDto.OpeningInput;
import app.marketplace.carsharing.ApprovalDto.OpeningView;
import app.marketplace.carsharing.ApprovalDto.EndInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/car-sharing")
@Tag(name = "Car Sharing, admin")
class AdminApprovalController {

    private final Approvals approvals;

    AdminApprovalController(Approvals approvals) {
        this.approvals = approvals;
    }

    @GetMapping("/opening")
    @Operation(operationId = "getCarSharingOpening", summary = "Whether Car Sharing is open, with its approvals, also the ended ones")
    OpeningView everything() {
        return approvals.everything();
    }

    @PutMapping("/opening")
    @Operation(operationId = "setCarSharingOpening", summary = "Open or close Car Sharing. Opening needs both approvals")
    OpeningView setOpen(@Valid @RequestBody OpeningInput input) {
        return approvals.setOpen(input.open());
    }

    @PostMapping("/approvals")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "recordCarSharingApproval", summary = "Record a legal or an insurance approval")
    ApprovalView add(@Valid @RequestBody ApprovalInput input) {
        return approvals.add(input);
    }

    @PostMapping("/approvals/{id}/end")
    @Operation(operationId = "endCarSharingApproval", summary = "End an approval now. It stays in the history")
    ApprovalView end(@PathVariable UUID id, @Valid @RequestBody EndInput input) {
        return approvals.end(id, input.reason());
    }
}
