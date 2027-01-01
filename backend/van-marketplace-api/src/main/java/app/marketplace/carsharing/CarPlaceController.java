package app.marketplace.carsharing;

import app.marketplace.carsharing.CarPlaceDto.Input;
import app.marketplace.carsharing.CarPlaceDto.View;
import app.marketplace.carsharing.CarTripDto.NewStop;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing places")
class CarPlaceController {

    private final CarPlaces places;
    private final CarTrips trips;

    CarPlaceController(CarPlaces places, CarTrips trips) {
        this.places = places;
        this.trips = trips;
    }

    @GetMapping("/trips/{id}/place-requests")
    @Operation(operationId = "listMyCarPlaceRequests", summary = "The places that I asked the owner of this trip for")
    List<View> mine(@PathVariable UUID id) {
        return places.mine(id);
    }

    @PostMapping("/trips/{id}/place-requests")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "askForCarPlace", summary = "Ask the owner to stop at another place, within the longest detour")
    List<View> ask(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return places.ask(id, input);
    }

    @GetMapping("/owner/trips/{id}/place-requests")
    @Operation(operationId = "listCarPlaceRequests", summary = "What passengers asked for on my trip")
    List<View> ofTrip(@PathVariable UUID id) {
        return places.ofTrip(id);
    }

    @PostMapping("/owner/trips/{id}/place-requests/{asked}/accept")
    @Operation(operationId = "acceptCarPlace", summary = "Add the place to my trip")
    List<View> accept(@PathVariable UUID id, @PathVariable UUID asked) {
        return places.answer(id, asked, true);
    }

    @PostMapping("/owner/trips/{id}/place-requests/{asked}/refuse")
    @Operation(operationId = "refuseCarPlace", summary = "Say no to the place")
    List<View> refuse(@PathVariable UUID id, @PathVariable UUID asked) {
        return places.answer(id, asked, false);
    }

    @PostMapping("/owner/trips/{id}/stops")
    @Operation(operationId = "addCarStop", summary = "Add a stop to my trip while it is on sale")
    CarTripDto.View add(@PathVariable UUID id, @Valid @RequestBody NewStop input) {
        places.add(id, input.placeId(), input.pickup(), input.dropoff());
        return trips.get(id);
    }
}
