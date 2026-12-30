package app.marketplace.carsharing;

import app.marketplace.carsharing.CarOwnerDto.CarCheck;
import app.marketplace.carsharing.CarOwnerDto.CarDecision;
import app.marketplace.carsharing.CarOwnerDto.CarSummary;
import app.marketplace.carsharing.CarOwnerDto.OwnerCheck;
import app.marketplace.carsharing.CarOwnerDto.OwnerDecision;
import app.marketplace.carsharing.CarOwnerDto.OwnerSummary;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/car-sharing")
@Tag(name = "Car Sharing, admin")
class AdminCarOwnerController {

    private final CarOwnerChecks checks;

    AdminCarOwnerController(CarOwnerChecks checks) {
        this.checks = checks;
    }

    @GetMapping("/owners")
    @Operation(operationId = "listCarOwners", summary = "Car owners, those that wait for a check first")
    List<OwnerSummary> owners() {
        return checks.owners();
    }

    @GetMapping("/owners/{id}")
    @Operation(operationId = "getCarOwnerCheck", summary = "A car owner with the state of all checks")
    OwnerCheck owner(@PathVariable UUID id) {
        return checks.owner(id);
    }

    @PostMapping("/owners/{id}/decision")
    @Operation(operationId = "decideCarOwner", summary = "Decide about a car owner. An approval needs approved papers")
    OwnerCheck decide(@PathVariable UUID id, @Valid @RequestBody OwnerDecision input) {
        return checks.decide(id, input);
    }

    @GetMapping("/cars")
    @Operation(operationId = "listSharedCars", summary = "Cars for Car Sharing, those that wait for a check first")
    List<CarSummary> cars() {
        return checks.cars();
    }

    @GetMapping("/cars/{id}")
    @Operation(operationId = "getSharedCarCheck", summary = "A car with the state of its checks")
    CarCheck car(@PathVariable UUID id) {
        return checks.car(id);
    }

    @PostMapping("/cars/{id}/decision")
    @Operation(operationId = "decideSharedCar", summary = "Decide about a car and how many seats it may offer")
    CarCheck decide(@PathVariable UUID id, @Valid @RequestBody CarDecision input) {
        return checks.decide(id, input);
    }
}
