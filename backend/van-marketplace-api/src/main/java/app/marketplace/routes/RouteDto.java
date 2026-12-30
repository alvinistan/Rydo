package app.marketplace.routes;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;

final class RouteDto {

    private RouteDto() {}

    /** An estimated distance is shown with "about". */
    @Schema(name = "RoadTravel")
    record TravelView(@NotNull Integer distanceKm, @NotNull Integer minutes, @NotNull Boolean estimated) {}

    @Schema(name = "AdminRoute")
    record RouteView(
            @NotNull UUID id, @NotNull UUID originId, @NotNull String origin, @NotNull UUID destinationId, @NotNull String destination,
            @NotNull Integer distanceKm, @NotNull Integer minutes, @NotNull Boolean estimated) {}

    @Schema(name = "RouteInput")
    record RouteInput(
            @NotNull UUID originId, @NotNull UUID destinationId, @NotNull @Min(1) @Max(1000) Integer distanceKm,
            @NotNull @Min(5) @Max(1440) Integer minutes) {}
}
