package app.marketplace.trips;

import app.marketplace.trips.TripDto.CancelInput;
import app.marketplace.trips.TripDto.DriverInput;
import app.marketplace.trips.TripDto.Offer;
import app.marketplace.trips.TripDto.OfferDetail;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Replacement;
import app.marketplace.trips.TripDto.SeatsInput;
import app.marketplace.trips.TripDto.SeatsView;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripDto.VanChoice;
import app.marketplace.trips.TripDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The search and the offer are public. Everything else belongs to the company that is logged in. */
@RestController
@RequestMapping("/api/v1/trips")
@Tag(name = "Trips")
class TripController {

    private final CompanyTrips trips;
    private final TripSearch search;
    private final TripRuns runs;

    TripController(CompanyTrips trips, TripSearch search, TripRuns runs) {
        this.trips = trips;
        this.runs = runs;
        this.search = search;
    }

    @GetMapping("/search")
    @Operation(operationId = "searchTrips", summary = "Trips that can be booked now, by time of pickup")
    List<Offer> search(
            @RequestParam UUID from, @RequestParam UUID to, @RequestParam LocalDate date,
            @RequestParam(defaultValue = "1") @Min(1) @Max(60) int passengers, @RequestParam(required = false) Product product) {
        return search.search(from, to, date, passengers, product);
    }

    @GetMapping("/{id}/offer")
    @Operation(operationId = "getTripOffer", summary = "One trip for passengers, with its stops and seats")
    OfferDetail offer(@PathVariable UUID id) {
        return search.detail(id);
    }

    @GetMapping
    @Operation(operationId = "listTrips", summary = "Trips of the company: the last 90 days and all that are planned")
    List<View> list() {
        return trips.list();
    }

    @GetMapping("/vans")
    @Operation(operationId = "listVansForTrip", summary = "Vans and drivers of the company, with what stops each at this time")
    List<VanChoice> vans(@RequestParam Instant departsAt, @RequestParam Instant arrivesAt) {
        return trips.vans(departsAt, arrivesAt);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createTrip", summary = "Write a return trip as a draft")
    View create(@Valid @RequestBody TripInput input) {
        return trips.create(input);
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getTrip", summary = "One trip of the company")
    View get(@PathVariable UUID id) {
        return trips.get(id);
    }

    @PutMapping("/{id}")
    @Operation(operationId = "updateTrip", summary = "Change a draft")
    View update(@PathVariable UUID id, @Valid @RequestBody TripInput input) {
        return trips.update(id, input);
    }

    @GetMapping("/{id}/seats")
    @Operation(operationId = "getTripSeats", summary = "The seats of an own trip: for sale, not for sale, booked")
    SeatsView seats(@PathVariable UUID id) {
        return trips.seats(id);
    }

    @PutMapping("/{id}/seats")
    @Operation(operationId = "changeTripSeats", summary = "Choose the seats for sale on this trip only. Seats with a passenger cannot be taken off sale")
    SeatsView changeSeats(@PathVariable UUID id, @Valid @RequestBody SeatsInput input) {
        return trips.changeSeats(id, input.closedSeats());
    }

    @PostMapping("/{id}/publish")
    @Operation(operationId = "publishTrip", summary = "Put a draft on sale with this driver. Reserves the van and the driver")
    View publish(@PathVariable UUID id, @Valid @RequestBody DriverInput input) {
        return trips.publish(id, input.driverId());
    }

    @PostMapping("/{id}/unpublish")
    @Operation(operationId = "unpublishTrip", summary = "Take a trip without passengers off sale, to change it")
    View unpublish(@PathVariable UUID id) {
        return trips.unpublish(id);
    }

    @PostMapping("/{id}/cancel")
    @Operation(operationId = "cancelTrip", summary = "Cancel a trip. Passengers get the whole price back")
    View cancel(@PathVariable UUID id, @Valid @RequestBody CancelInput input) {
        return trips.cancel(id, input.reason(), Boolean.TRUE.equals(input.refundPassengers()));
    }

    @PostMapping("/{id}/start")
    @Operation(operationId = "startTrip", summary = "Start a trip instead of its driver, from one hour before departure")
    View start(@PathVariable UUID id) {
        runs.startOwn(id);
        return trips.get(id);
    }

    @PostMapping("/{id}/complete")
    @Operation(operationId = "completeTrip", summary = "Finish a trip instead of its driver. The company can then be paid for it")
    View complete(@PathVariable UUID id) {
        runs.completeOwn(id);
        return trips.get(id);
    }

    @PostMapping("/{id}/assignments/replace-driver")
    @Operation(operationId = "replaceTripDriver", summary = "Give a trip on sale to another driver")
    View replaceDriver(@PathVariable UUID id, @Valid @RequestBody Replacement input) {
        return trips.replaceDriver(id, input.driverId(), input.reason());
    }
}
