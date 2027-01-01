package app.marketplace.releases;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Numbers of a trip and when its passengers were released. No passenger is named here. */
final class ReleaseDto {

    private ReleaseDto() {}

    @Schema(name = "PassengerReleaseSettings")
    record Settings(@Schema(description = "Whether details are released without an admin") @NotNull Boolean automatic, @NotNull Integer hoursBefore) {}

    @Schema(name = "PassengerReleaseSettingsInput")
    record SettingsInput(@NotNull Boolean automatic, @Schema(description = "Hours before the departure") @NotNull @Min(1) @Max(168) Integer hoursBefore) {}

    @Schema(name = "PassengerReleaseTrip")
    record TripRow(
            @NotNull PassengerReleases.Service service, @NotNull UUID tripId, @NotNull String reference, @NotNull String owner, @NotNull Places.Name from,
            @NotNull Places.Name to, @NotNull Instant departsAt, @NotNull Integer bookings, @NotNull Integer seats, @NotNull Integer passengers, @NotNull Integer women,
            @NotNull Integer men, @NotNull Integer notStated, @NotNull PassengerReleases.Status status,
            @Schema(description = "When the details are released automatically, unless an admin does it before") Instant releasesAt, Instant releasedAt,
            @Schema(description = "The admin. Missing for an automatic release") String releasedBy) {}

    @Schema(name = "PassengerRelease")
    record Released(
            @NotNull PassengerReleases.Service service, @NotNull UUID tripId, @NotNull String reference, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull Instant departsAt, @NotNull PassengerReleases.Status status, @Schema(description = "When the automatic release was due") Instant scheduledFor,
            @NotNull Instant releasedAt, @Schema(description = "The admin. Missing for an automatic release") String releasedBy) {}

    @Schema(name = "PassengerReleaseChange")
    record Change(@NotNull Boolean automatic, @NotNull Integer hoursBefore, @NotNull Instant at, @NotNull String by) {}

    @Schema(name = "PassengerReleaseHistory", description = "The newest first")
    record History(@NotNull List<Released> releases, @NotNull List<Change> changes) {}
}
