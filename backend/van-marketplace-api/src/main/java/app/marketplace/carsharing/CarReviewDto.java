package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Shapes of ratings and reviews. */
final class CarReviewDto {

    private CarReviewDto() {}

    @Schema(name = "CarReviewAbout", enumAsRef = true)
    enum About { OWNER, PASSENGER }

    @Schema(name = "CarReviewInput")
    record Input(@NotNull @Min(1) @Max(5) Integer rating, @Size(max = 1000) String comment) {}

    @Schema(name = "CarReview")
    record Review(
            @NotNull UUID id, @Schema(description = "Of the writer, shortened. Empty when there is no name") @NotNull String name, @NotNull Integer rating,
            String comment, @NotNull Instant at) {}

    @Schema(name = "CarBookingReviews")
    record OfBooking(
            @Schema(description = "The other person, shortened. Empty when there is no name") @NotNull String name, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @Schema(description = "Until when I can write. Missing when I have written, or cannot any more") Instant until, Review mine,
            @Schema(description = "Missing until both have written or the time is over") Review theirs) {}

    @Schema(name = "CarRating")
    record Rating(@NotNull BigDecimal average, @NotNull Integer count) {}

    @Schema(name = "CarPassengerToRate")
    record ToRate(@NotNull UUID bookingId, @NotNull String name, @NotNull Instant departsAt, @NotNull Instant until) {}

    @Schema(name = "CarOwnerReviews")
    record Mine(
            @Schema(description = "Missing without reviews") Rating rating, @Schema(description = "How many gave 1, 2, 3, 4 and 5 stars") @NotNull List<Integer> stars,
            @NotNull List<Review> reviews, @NotNull List<ToRate> toRate) {}

    @Schema(name = "CarOwnerProfile")
    record Profile(
            @NotNull String name, @NotNull LocalDate since, @Schema(description = "Missing without reviews") Rating rating, @NotNull Integer tripsFinished,
            @Schema(description = "Trips that the owner cancelled although passengers had paid") @NotNull Integer tripsCancelled,
            @Schema(description = "Usual time until an answer to a price offer. Missing with few answers") Integer answerMinutes, @NotNull List<Review> reviews) {}

    @Schema(name = "AdminCarReview")
    record AdminView(
            @NotNull UUID id, @NotNull String booking, @NotNull About about, @NotNull UUID ownerId, @NotNull String author, @NotNull String person,
            @NotNull Integer rating, String comment, @NotNull Instant at, @NotNull @Schema(description = "Whether people can see it already") Boolean open,
            @Schema(description = "Only for a hidden review") String hiddenReason) {}

    @Schema(name = "HideCarReviewInput")
    record HideInput(@NotBlank @Size(max = 500) String reason) {}
}
