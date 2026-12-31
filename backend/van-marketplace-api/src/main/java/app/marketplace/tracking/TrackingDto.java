package app.marketplace.tracking;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;

/** Shared cars use the same words, except for what is said only about a van. */
public final class TrackingDto {

    private TrackingDto() {}

    @Schema(name = "LocationPoint", description = "Its age and not its time, because the clock of a phone can be wrong")
    public record Point(
            @NotNull @PositiveOrZero @Max(86_400_000) Integer ageMs, @NotNull @Min(-90) @Max(90) Double latitude, @NotNull @Min(-180) @Max(180) Double longitude,
            @Schema(description = "In metres") @PositiveOrZero Float accuracyM) {}

    @Schema(name = "LocationInput")
    public record Input(@Schema(description = "Also the points that could not be sent earlier") @NotEmpty @Size(max = 200) List<@Valid @NotNull Point> points) {}

    @Schema(name = "LocationAnswer")
    public record Answer(@Schema(description = "When to send the next points") @NotNull Integer nextInSeconds) {}

    @Schema(name = "TrackingState")
    public enum State { WAITING, ON_THE_ROAD, ENDED }

    @Schema(name = "TrackingPosition")
    public record Position(@NotNull Double latitude, @NotNull Double longitude, Float accuracyM, @NotNull Instant at) {}

    @Schema(name = "TrackingNow", description = "What changes on the road. The live connection sends the same")
    record Now(
            @NotNull State state, @Schema(description = "Only on the road, after the first point of the driver") Position position,
            @Schema(description = "At the drop-off, by the timetable and how late the van is") Instant arrivesAt, Integer lateMinutes) {}

    @Schema(name = "TrackingStop")
    public record Stop(@NotNull Places.Name place, @NotNull Double latitude, @NotNull Double longitude, @NotNull Instant at) {}

    @Schema(name = "Tracking")
    record View(
            @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Places.Name dropoff, @NotNull Instant departsAt, @NotNull List<Stop> stops, @NotNull String company, @NotNull String vehicle,
            @NotNull String registrationNumber, String driver, @NotNull Now now,
            @Schema(description = "Send this as the first message to /api/v1/live. Valid for one minute") @NotNull String ticket) {}

    @Schema(name = "TripShare")
    public record Share(@Schema(description = "Empty when the trip is not shared") String link) {}

    @Schema(name = "SharedTripInput")
    public record SharedInput(@Schema(description = "From the link") @NotBlank @Size(max = 100) String token) {}
}
