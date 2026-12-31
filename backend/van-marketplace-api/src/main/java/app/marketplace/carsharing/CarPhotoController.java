package app.marketplace.carsharing;

import app.marketplace.carsharing.CarPhotos.OfBooking;
import app.marketplace.carsharing.CarPhotos.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/car-sharing")
@Tag(name = "Car Sharing photos")
class CarPhotoController {

    private final CarPhotos photos;

    CarPhotoController(CarPhotos photos) {
        this.photos = photos;
    }

    @GetMapping("/trips/{id}/photos/{view}")
    @Operation(operationId = "openCarPhoto", summary = "A photo of the car of a trip on sale, without the number plate")
    ResponseEntity<byte[]> car(@PathVariable UUID id, @PathVariable View view) {
        return photos.car(id, view);
    }

    @GetMapping("/trips/{id}/owner-photo")
    @Operation(operationId = "openCarOwnerPhoto", summary = "The face of the owner of a trip on sale. For people who are logged in")
    ResponseEntity<byte[]> owner(@PathVariable UUID id) {
        return photos.owner(id);
    }

    @GetMapping("/bookings/{id}/photos/{photo}")
    @Operation(operationId = "openCarBookingPhoto", summary = "The front of the car or the face of the owner, for the passenger until the trip is over")
    ResponseEntity<byte[]> ofBooking(@PathVariable UUID id, @PathVariable OfBooking photo) {
        return photos.ofBooking(id, photo);
    }
}
