package app.marketplace.releases;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;

/** What the owner and the driver of a trip may always see. It names nobody. */
@Schema(name = "PassengerSummary", description = "The numbers of a trip. They name nobody")
public record PassengerSummary(
        @NotNull PassengerReleases.Status status, @Schema(description = "Whether this person can see now who travels") @NotNull Boolean shown,
        @Schema(description = "When the details are released automatically, unless an admin does it before") Instant releasesAt, Instant releasedAt,
        @Schema(description = "Confirmed bookings") @NotNull Integer bookings, @Schema(description = "Booked seats") @NotNull Integer seats,
        @NotNull Integer passengers, @NotNull Integer women, @NotNull Integer men,
        @Schema(description = "Passengers who did not say whether they are a woman or a man") @NotNull Integer notStated) {}
