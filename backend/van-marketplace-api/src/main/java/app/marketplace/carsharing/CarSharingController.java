package app.marketplace.carsharing;

import app.marketplace.carsharing.PricingApprovalDto.StatusView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing")
class CarSharingController {

    private final PricingApprovals approvals;

    CarSharingController(PricingApprovals approvals) {
        this.approvals = approvals;
    }

    @GetMapping("/status")
    @Operation(operationId = "getCarSharingStatus", summary = "Whether Car Sharing is open, and how owners may charge")
    ResponseEntity<StatusView> status() {
        var open = approvals.openMethods();
        return ResponseEntity.ok().cacheControl(CacheControl.noCache()).body(new StatusView(!open.isEmpty(), open));
    }
}
