package app.marketplace.reviews;

import app.marketplace.locations.Places;
import app.marketplace.owners.CompanyRatings;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;

final class ReviewDto {

    private ReviewDto() {}

    @Schema(name = "ReviewPraise", enumAsRef = true)
    enum Praise { ON_TIME, CLEAN_VAN, SAFE_DRIVING, HELPFUL_DRIVER }

    @Schema(name = "ReviewInput")
    record Input(@NotNull @Min(1) @Max(5) Integer rating, @NotNull Set<@NotNull Praise> praise, @Size(max = 1000) String comment) {}

    @Schema(name = "Review", description = "Without the family name of the passenger")
    record View(@NotNull String author, @NotNull Integer rating, @NotNull List<Praise> praise, String comment, @NotNull Instant at) {}

    @Schema(name = "CompanyReviews")
    record OfCompany(@NotNull String company, CompanyRatings.Rating rating, @Schema(description = "The newest 50") @NotNull List<View> reviews) {}

    @Schema(name = "OwnReview")
    record Own(@NotNull Integer rating, @NotNull List<Praise> praise, String comment, @NotNull Instant at) {}

    // ---- for the company

    @Schema(name = "CompanyReview", description = "Without the family name of the passenger and without the booking")
    record CompanyView(
            @NotNull UUID id, @NotNull String author, @NotNull Integer rating, @NotNull List<Praise> praise, String comment, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull String registrationNumber, String driver) {}

    @Schema(name = "VanRating")
    record VanRating(@NotNull String registrationNumber, @NotNull BigDecimal average, @NotNull Integer reviews) {}

    @Schema(name = "MyCompanyReviews")
    record Mine(
            CompanyRatings.Rating rating, @Schema(description = "How many reviews gave 1, 2, 3, 4 and 5 stars") @NotNull List<Integer> stars,
            @NotNull List<VanRating> vans, @Schema(description = "The newest 200") @NotNull List<CompanyView> reviews) {}

    // ---- for admins

    @Schema(name = "AdminReview")
    record AdminView(
            @NotNull UUID id, @NotNull String booking, @NotNull String company, @NotNull String author, @NotNull Integer rating, @NotNull List<Praise> praise,
            String comment, @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Boolean hidden, @NotNull Instant at) {}

    @Schema(name = "ReviewDecision")
    record Decision(@NotNull Boolean hidden, @NotBlank @Size(max = 300) String reason) {}
}
