package app.marketplace.releases;

import app.marketplace.releases.ReleaseDto.History;
import app.marketplace.releases.ReleaseDto.Settings;
import app.marketplace.releases.ReleaseDto.SettingsInput;
import app.marketplace.releases.ReleaseDto.TripRow;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/passenger-releases")
@Tag(name = "Passenger information, admin")
class ReleaseController {

    private final PassengerReleases releases;

    ReleaseController(PassengerReleases releases) {
        this.releases = releases;
    }

    @GetMapping("/{service}/trips")
    @Operation(operationId = "listPassengerReleases", summary = "Trips that have not ended, with the numbers of passengers and whether their details are released")
    List<TripRow> upcoming(
            @PathVariable PassengerReleases.Service service, @RequestParam(defaultValue = "true") boolean booked, @RequestParam(required = false) @Size(max = 100) String text) {
        return releases.upcoming(service, booked, text);
    }

    @PostMapping("/{service}/trips/{id}")
    @Operation(operationId = "releasePassengers", summary = "Let the owner and the driver of this trip see now who travels")
    TripRow release(@PathVariable PassengerReleases.Service service, @PathVariable UUID id) {
        return releases.release(service, id).getFirst();
    }

    @GetMapping("/settings")
    @Operation(operationId = "getPassengerReleaseSettings", summary = "When details are released automatically")
    Settings settings() {
        return releases.settings();
    }

    @PutMapping("/settings")
    @Operation(operationId = "changePassengerReleaseSettings", summary = "Switch the automatic release on or off, or change its hours. It counts at once for trips that are not released")
    Settings change(@Valid @RequestBody SettingsInput input) {
        return releases.change(input);
    }

    @GetMapping("/history")
    @Operation(operationId = "listPassengerReleaseHistory", summary = "Who released what and when, and every change of the settings")
    History history() {
        return releases.history();
    }
}
