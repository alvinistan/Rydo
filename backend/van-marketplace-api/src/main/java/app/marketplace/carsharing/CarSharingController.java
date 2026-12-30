package app.marketplace.carsharing;

import app.marketplace.carsharing.ApprovalDto.StatusView;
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

    private final Approvals approvals;

    CarSharingController(Approvals approvals) {
        this.approvals = approvals;
    }

    @GetMapping("/status")
    @Operation(operationId = "getCarSharingStatus", summary = "Whether Car Sharing is open")
    ResponseEntity<StatusView> status() {
        return ResponseEntity.ok().cacheControl(CacheControl.noCache()).body(new StatusView(approvals.isOpen()));
    }
}
