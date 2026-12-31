package app.marketplace.tracking;

import app.marketplace.tracking.TrackingDto.Answer;
import app.marketplace.tracking.TrackingDto.Input;
import app.marketplace.tracking.TrackingDto.Share;
import app.marketplace.tracking.TrackingDto.SharedInput;
import app.marketplace.tracking.TrackingDto.View;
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
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Tag(name = "Tracking")
class TrackingController {

    private final Tracking tracking;

    TrackingController(Tracking tracking) {
        this.tracking = tracking;
    }

    @PostMapping("/api/v1/driver/trips/{id}/location")
    @Operation(operationId = "sendLocation", summary = "Where the van is. Only from the driver, and only while the trip is on the road")
    Answer record(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return tracking.record(id, input.points());
    }

    @GetMapping("/api/v1/bookings/{id}/tracking")
    @Operation(operationId = "getTracking", summary = "Where the van of an own booking is")
    View get(@PathVariable UUID id) {
        return tracking.of(id);
    }

    @GetMapping("/api/v1/bookings/{id}/share")
    @Operation(operationId = "getTripShare", summary = "The link for family and friends, if there is one")
    Share share(@PathVariable UUID id) {
        return tracking.share(id);
    }

    @PostMapping("/api/v1/bookings/{id}/share")
    @Operation(operationId = "startTripShare", summary = "Make a link with which anybody can follow the van until the trip ends")
    Share start(@PathVariable UUID id) {
        return tracking.startSharing(id);
    }

    @DeleteMapping("/api/v1/bookings/{id}/share")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "stopTripShare", summary = "Stop the link at once")
    void stop(@PathVariable UUID id) {
        tracking.stopSharing(id);
    }

    @PostMapping("/api/v1/tracking/shared")
    @Operation(operationId = "getSharedTrip", summary = "Follow a van with a link, without a login. Says nothing about the passenger")
    View shared(@Valid @RequestBody SharedInput input) {
        return tracking.shared(input.token());
    }
}
