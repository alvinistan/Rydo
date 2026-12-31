package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import app.marketplace.tracking.TrackingDto.Position;
import app.marketplace.tracking.TrackingDto.State;
import app.marketplace.tracking.TrackingDto.Stop;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;

final class CarTrackingDto {

    private CarTrackingDto() {}

    @Schema(name = "CarTrackingNow", description = "What changes on the road. The live connection sends the same")
    record Now(
            @NotNull State state, @Schema(description = "Only on the road, after the first point of the owner's phone") Position position,
            @Schema(description = "At the drop-off, by the timetable and how late the car is") Instant arrivesAt, Integer lateMinutes,
            @Schema(description = "To the drop-off, about") Integer kmLeft, @Schema(description = "Empty after the last one") Places.Name nextStop) {

        static Now of(State state) {
            return new Now(state, null, null, null, null, null);
        }
    }

    @Schema(name = "CarTracking")
    record View(
            @NotNull Places.Name from, @NotNull Places.Name to, @NotNull Places.Name dropoff, @NotNull Instant departsAt, @NotNull List<Stop> stops,
            @NotNull String car, @NotNull String registrationNumber, @Schema(description = "The owner, with a short name") @NotNull String driver,
            @Schema(description = "The first name of the passenger who shared the trip. Only with a link") String traveller, @NotNull Now now,
            @Schema(description = "Send this as the first message to /api/v1/live. Valid for one minute") @NotNull String ticket) {}
}
