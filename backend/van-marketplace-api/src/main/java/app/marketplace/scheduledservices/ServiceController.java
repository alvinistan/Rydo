package app.marketplace.scheduledservices;

import app.marketplace.scheduledservices.ServiceDto.NewService;
import app.marketplace.scheduledservices.ServiceDto.PlanInput;
import app.marketplace.scheduledservices.ServiceDto.Status;
import app.marketplace.scheduledservices.ServiceDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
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

/** Everything here belongs to the company that is logged in. Passengers see the trips, not the service. */
@RestController
@RequestMapping("/api/v1/scheduled-services")
@Tag(name = "Daily services")
class ServiceController {

    private final CompanyServices services;

    ServiceController(CompanyServices services) {
        this.services = services;
    }

    @GetMapping
    @Operation(operationId = "listServices", summary = "Daily services of the company with their next days")
    List<View> list() {
        return services.list();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createService", summary = "Start a daily service. Its next days go on sale at once")
    View create(@Valid @RequestBody NewService input) {
        return services.create(input);
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getService", summary = "One daily service")
    View get(@PathVariable UUID id) {
        return services.get(id);
    }

    @PutMapping("/{id}")
    @Operation(operationId = "updateService", summary = "Change a daily service. Days with bookings stay as they are")
    View update(@PathVariable UUID id, @Valid @RequestBody PlanInput input) {
        return services.update(id, input);
    }

    @PostMapping("/{id}/generate-trips")
    @Operation(operationId = "generateServiceTrips", summary = "Try the missing days again now, instead of within the hour")
    View generate(@PathVariable UUID id) {
        return services.generate(id);
    }

    @PostMapping("/{id}/pause")
    @Operation(operationId = "pauseService", summary = "Take all days without bookings off sale")
    View pause(@PathVariable UUID id) {
        return services.turn(id, Status.PAUSED);
    }

    @PostMapping("/{id}/resume")
    @Operation(operationId = "resumeService", summary = "Put the days on sale again")
    View resume(@PathVariable UUID id) {
        return services.turn(id, Status.ACTIVE);
    }
}
