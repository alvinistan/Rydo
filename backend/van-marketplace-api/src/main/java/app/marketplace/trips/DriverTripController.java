package app.marketplace.trips;

import app.marketplace.trips.TripDto.DriverTrip;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The trips of the driver who is logged in. */
@RestController
@RequestMapping("/api/v1/driver/trips")
@Tag(name = "Trips of a driver")
class DriverTripController {

    private final TripRuns runs;

    DriverTripController(TripRuns runs) {
        this.runs = runs;
    }

    @GetMapping
    @Operation(operationId = "listDriverTrips", summary = "Own trips: the last 90 days and all that are planned")
    List<DriverTrip> list() {
        return runs.list();
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getDriverTrip", summary = "One own trip")
    DriverTrip get(@PathVariable UUID id) {
        return runs.get(id);
    }

    @PostMapping("/{id}/acknowledge")
    @Operation(operationId = "acknowledgeDriverTrip", summary = "Tell the company that the driver has seen the trip")
    DriverTrip acknowledge(@PathVariable UUID id) {
        return runs.acknowledge(id);
    }

    @PostMapping("/{id}/start")
    @Operation(operationId = "startDriverTrip", summary = "Start the trip, from one hour before departure")
    DriverTrip start(@PathVariable UUID id) {
        return runs.start(id);
    }

    @PostMapping("/{id}/complete")
    @Operation(operationId = "completeDriverTrip", summary = "Finish the trip. The company can then be paid for it")
    DriverTrip complete(@PathVariable UUID id) {
        return runs.complete(id);
    }
}
