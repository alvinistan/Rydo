package app.marketplace.owners;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;

/** How passengers rate companies. The module for reviews answers it, so that search can show ratings without depending on it. */
public interface CompanyRatings {

    @Schema(name = "CompanyRating")
    record Rating(@Schema(description = "From 1 to 5, with one decimal") @NotNull BigDecimal average, @NotNull Integer reviews) {}

    /** Companies without a review are missing. */
    Map<UUID, Rating> of(Collection<UUID> ownerIds);
}
