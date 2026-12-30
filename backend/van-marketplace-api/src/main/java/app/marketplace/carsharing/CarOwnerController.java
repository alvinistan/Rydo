package app.marketplace.carsharing;

import app.marketplace.carsharing.CarOwnerDto.ContactInput;
import app.marketplace.carsharing.CarOwnerDto.OwnerView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Everything here is about the person who is logged in. */
@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing, owner")
class CarOwnerController {

    private final CarOwners owners;

    CarOwnerController(CarOwners owners) {
        this.owners = owners;
    }

    @GetMapping("/owner")
    @Operation(operationId = "getMyCarSharing", summary = "My registration for Car Sharing, also before I start")
    OwnerView mine() {
        return owners.mine();
    }

    @PutMapping("/emergency-contact")
    @Operation(operationId = "saveMyEmergencyContact", summary = "Whom to call in an emergency. Other travellers never see it")
    OwnerView contact(@Valid @RequestBody ContactInput input) {
        return owners.saveEmergencyPhone(input.phone());
    }

    @PostMapping("/owner/submit")
    @Operation(operationId = "submitMyCarSharing", summary = "Ask to become a car owner, after the details, licence and bank account were sent")
    OwnerView submit() {
        return owners.submit();
    }

    @PostMapping("/cars/{vehicleId}/submit")
    @Operation(operationId = "submitSharedCar", summary = "Ask to share a car, after its papers and photos were sent")
    OwnerView submitCar(@PathVariable UUID vehicleId) {
        return owners.submitCar(vehicleId);
    }
}
