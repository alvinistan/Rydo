package app.marketplace.vehicleverification;

import app.marketplace.vehicles.VehicleDto.PhotoView;
import app.marketplace.vehicles.VehicleReview;
import app.marketplace.vehicleverification.VehicleChecks.DecisionInput;
import app.marketplace.vehicleverification.VehicleChecks.Detail;
import app.marketplace.vehicleverification.VehicleChecks.Summary;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/vehicles")
@Tag(name = "Vehicle checks, admin")
class VehicleCheckController {

    private final VehicleChecks checks;
    private final VehicleReview review;

    VehicleCheckController(VehicleChecks checks, VehicleReview review) {
        this.checks = checks;
        this.review = review;
    }

    @GetMapping
    @Operation(operationId = "listVehicleChecks", summary = "Vehicles of all companies, those that wait for a check first")
    List<Summary> list() {
        return checks.list();
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getVehicleCheck", summary = "All details of a vehicle. Each look is recorded")
    Detail detail(@PathVariable UUID id) {
        return checks.detail(id);
    }

    @GetMapping("/{id}/documents/{documentId}")
    @Operation(operationId = "openCheckedVehicleDocument", summary = "A paper of a vehicle")
    ResponseEntity<byte[]> openDocument(@PathVariable UUID id, @PathVariable UUID documentId) {
        return review.openDocument(id, documentId);
    }

    @GetMapping("/{id}/images/{view}")
    @Operation(operationId = "openCheckedVehiclePhoto", summary = "A photo of a vehicle")
    ResponseEntity<byte[]> openPhoto(@PathVariable UUID id, @PathVariable PhotoView view) {
        return review.openPhoto(id, view);
    }

    @PostMapping("/{id}/decision")
    @Operation(operationId = "decideVehicle", summary = "Approve with the confirmed seats, ask for more, reject, suspend or restore")
    Detail decide(@PathVariable UUID id, @Valid @RequestBody DecisionInput input) {
        return checks.decide(id, input);
    }
}
