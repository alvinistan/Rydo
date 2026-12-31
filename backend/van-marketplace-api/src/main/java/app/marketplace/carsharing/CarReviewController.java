package app.marketplace.carsharing;

import app.marketplace.carsharing.CarReviewDto.AdminView;
import app.marketplace.carsharing.CarReviewDto.HideInput;
import app.marketplace.carsharing.CarReviewDto.Input;
import app.marketplace.carsharing.CarReviewDto.Mine;
import app.marketplace.carsharing.CarReviewDto.OfBooking;
import app.marketplace.carsharing.CarReviewDto.Profile;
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
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
@Tag(name = "Car Sharing reviews")
class CarReviewController {

    private final CarReviews reviews;
    private final CarTripSearch search;

    CarReviewController(CarReviews reviews, CarTripSearch search) {
        this.reviews = reviews;
        this.search = search;
    }

    @GetMapping("/car-sharing/trips/{id}/owner")
    @Operation(operationId = "getCarOwnerProfile", summary = "The owner of a trip on sale, with the reviews of passengers")
    Profile profile(@PathVariable UUID id) {
        return search.profile(id);
    }

    @GetMapping("/car-sharing/bookings/{id}/review")
    @Operation(operationId = "getCarBookingReviews", summary = "What the two people of a booking wrote about each other. For both of them")
    OfBooking ofBooking(@PathVariable UUID id) {
        return reviews.ofBooking(id);
    }

    @PostMapping("/car-sharing/bookings/{id}/review")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "rateCarTraveller", summary = "Rate the other person of a finished trip, once and within 7 days")
    OfBooking write(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return reviews.write(id, input);
    }

    @GetMapping("/car-sharing/owner/reviews")
    @Operation(operationId = "getMyCarReviews", summary = "What passengers wrote about me, and the passengers I can rate")
    Mine mine() {
        return reviews.ofOwner();
    }

    @GetMapping("/admin/car-sharing/reviews")
    @Operation(operationId = "listCarReviews", summary = "All reviews, the newest first")
    List<AdminView> list(@RequestParam(defaultValue = "false") boolean low) {
        return reviews.list(low);
    }

    @PostMapping("/admin/car-sharing/reviews/{id}/hide")
    @Operation(operationId = "hideCarReview", summary = "Take a review off the pages. It does not count for the rating any more")
    AdminView hide(@PathVariable UUID id, @Valid @RequestBody HideInput input) {
        return reviews.hide(id, input.reason());
    }

    @PostMapping("/admin/car-sharing/reviews/{id}/show")
    @Operation(operationId = "showCarReview", summary = "Show a hidden review again")
    AdminView show(@PathVariable UUID id) {
        return reviews.show(id);
    }
}
