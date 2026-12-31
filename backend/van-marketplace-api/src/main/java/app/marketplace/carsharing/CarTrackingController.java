package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTrackingDto.View;
import app.marketplace.tracking.TrackingDto.Answer;
import app.marketplace.tracking.TrackingDto.Input;
import app.marketplace.tracking.TrackingDto.Share;
import app.marketplace.tracking.TrackingDto.SharedInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing, tracking")
class CarTrackingController {

    private final CarTracking tracking;

    CarTrackingController(CarTracking tracking) {
        this.tracking = tracking;
    }

    @PostMapping("/owner/trips/{id}/location")
    @Operation(operationId = "sendCarLocation", summary = "Where the car is. Only from its owner, and only while the trip is on the road")
    Answer record(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return tracking.record(id, input.points());
    }

    @GetMapping("/owner/trips/{id}/tracking")
    @Operation(operationId = "getMyCarTracking", summary = "What the passengers of my trip see, up to the last stop")
    View ofTrip(@PathVariable UUID id) {
        return tracking.ofTrip(id);
    }

    @GetMapping("/bookings/{id}/tracking")
    @Operation(operationId = "getCarTracking", summary = "Where the car of an own booking is")
    View get(@PathVariable UUID id) {
        return tracking.of(id);
    }

    @GetMapping("/bookings/{id}/share")
    @Operation(operationId = "getCarTripShare", summary = "The link for family and friends, if there is one")
    Share share(@PathVariable UUID id) {
        return tracking.share(id);
    }

    @PostMapping("/bookings/{id}/share")
    @Operation(operationId = "startCarTripShare", summary = "Make a link with which anybody can follow the car until the trip ends")
    Share start(@PathVariable UUID id) {
        return tracking.startSharing(id);
    }

    @DeleteMapping("/bookings/{id}/share")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "stopCarTripShare", summary = "Stop the link at once")
    void stop(@PathVariable UUID id) {
        tracking.stopSharing(id);
    }

    @PostMapping("/shared-trip")
    @Operation(operationId = "getSharedCarTrip", summary = "Follow a car with a link, without a login. Says only the first name of the passenger")
    View shared(@Valid @RequestBody SharedInput input) {
        return tracking.shared(input.token());
    }
}
