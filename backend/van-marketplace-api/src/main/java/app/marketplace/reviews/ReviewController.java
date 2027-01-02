package app.marketplace.reviews;

import app.marketplace.reviews.ReviewDto.AdminView;
import app.marketplace.reviews.ReviewDto.Decision;
import app.marketplace.reviews.ReviewDto.Input;
import app.marketplace.reviews.ReviewDto.Mine;
import app.marketplace.reviews.ReviewDto.OfCompany;
import app.marketplace.reviews.ReviewDto.Own;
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

/** The admin paths are only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Reviews")
class ReviewController {

    private final Reviews reviews;

    ReviewController(Reviews reviews) {
        this.reviews = reviews;
    }

    @GetMapping("/trips/{id}/reviews")
    @Operation(operationId = "listCompanyReviews", summary = "What passengers say about the company of a trip that is on sale", security = {})
    OfCompany ofTrip(@PathVariable UUID id) {
        return reviews.ofTrip(id);
    }

    @GetMapping("/owner/reviews")
    @Operation(operationId = "getMyCompanyReviews", summary = "What passengers say about my company, and the rating of each van")
    Mine mine() {
        return reviews.mine();
    }

    @GetMapping("/bookings/to-review")
    @Operation(operationId = "listBookingsToReview", summary = "Own bookings that can be rated now")
    List<UUID> open() {
        return reviews.open();
    }

    @GetMapping("/bookings/{id}/review")
    @Operation(operationId = "getOwnReview", summary = "The review of an own booking")
    Own own(@PathVariable UUID id) {
        return reviews.own(id);
    }

    @PostMapping("/bookings/{id}/review")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "reviewTrip", summary = "Rate a finished trip, once and within 30 days")
    Own write(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return reviews.write(id, input);
    }

    @GetMapping("/admin/reviews")
    @Operation(operationId = "listReviews", summary = "The newest 200 reviews of van trips")
    List<AdminView> list(@RequestParam(defaultValue = "false") boolean hidden) {
        return reviews.list(hidden);
    }

    @PostMapping("/admin/reviews/{id}/decision")
    @Operation(operationId = "decideReview", summary = "Hide a review, or show it again. Its text never changes")
    AdminView decide(@PathVariable UUID id, @Valid @RequestBody Decision input) {
        return reviews.decide(id, input);
    }
}
