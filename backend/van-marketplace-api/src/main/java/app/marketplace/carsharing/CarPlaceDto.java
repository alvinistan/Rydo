package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.UUID;

final class CarPlaceDto {

    private CarPlaceDto() {}

    @Schema(name = "CarPlaceRequestStatus", enumAsRef = true)
    enum Status { SENT, ACCEPTED, REFUSED }

    @Schema(name = "NewCarPlaceRequest")
    record Input(@NotNull UUID placeId, @Schema(description = "To get on there, or else to get off") @NotNull Boolean pickup) {}

    @Schema(name = "CarPlaceRequest", description = "A passenger asks the owner to stop at another place")
    record View(
            @NotNull UUID id, @NotNull Places.Name place, @NotNull Boolean pickup, @NotNull Status status, @NotNull Integer extraKm, @NotNull Integer extraMinutes,
            @NotNull Instant askedAt, @Schema(description = "Who asks. Only for the owner") String name,
            @Schema(description = "The stop of the trip, after the owner has agreed") UUID stopId) {}
}
