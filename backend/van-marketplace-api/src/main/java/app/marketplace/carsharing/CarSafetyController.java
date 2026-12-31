package app.marketplace.carsharing;

import app.marketplace.carsharing.CarBookingDto.BlockedPerson;
import app.marketplace.carsharing.CarBookingDto.EmergencyContact;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Reports and emergencies themselves go to the team, see the help endpoints. */
@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing safety")
class CarSafetyController {

    private final CarSafety safety;

    CarSafetyController(CarSafety safety) {
        this.safety = safety;
    }

    @GetMapping("/emergency-contact")
    @Operation(operationId = "getMyEmergencyContact", summary = "Whom we tell in an emergency. Other travellers never see it")
    EmergencyContact contact() {
        return new EmergencyContact(safety.emergencyPhone().orElse(null));
    }

    @GetMapping("/blocks")
    @Operation(operationId = "listBlockedPeople", summary = "People I do not want to travel with")
    List<BlockedPerson> blocked() {
        return safety.blocked();
    }

    @PostMapping("/bookings/{id}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "blockCarTraveller", summary = "Block the other person of a booking. The two do not see trips of each other, and the person is not told")
    void block(@PathVariable UUID id) {
        safety.block(id);
    }

    @DeleteMapping("/blocks/{personId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "unblockPerson", summary = "Allow trips together again")
    void unblock(@PathVariable UUID personId) {
        safety.unblock(personId);
    }
}
