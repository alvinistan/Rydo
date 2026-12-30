package app.marketplace.locations;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

final class PlaceDto {

    private PlaceDto() {}

    enum PlaceType { TOWN, AIRPORT, BUS_STAND, LANDMARK, STOP }

    enum PositionSource { GEONAMES, ESTIMATE, TOWN, COMPANY, ADMIN }

    @Schema(name = "Place")
    record PlaceView(
            @NotNull UUID id, @NotNull PlaceType type, @NotNull String nameEn, String nameTa, String nameSi,
            @NotNull String areaEn, String areaTa, String areaSi, @NotNull Double latitude, @NotNull Double longitude) {

        static PlaceView of(Places.Place p) {
            return new PlaceView(
                    p.id(), PlaceType.valueOf(p.type()), p.nameEn(), p.nameTa(), p.nameSi(), p.areaEn(), p.areaTa(), p.areaSi(),
                    p.latitude(), p.longitude());
        }
    }

    /** Without a position, the stop is shown at its town. */
    @Schema(name = "StopInput")
    record StopInput(
            @NotNull UUID townId, @NotBlank @Size(max = 100) String name,
            @DecimalMin("5.8") @DecimalMax("10.0") Double latitude, @DecimalMin("79.4") @DecimalMax("82.0") Double longitude,
            @NotNull Boolean active) {}

    @Schema(name = "CompanyStop")
    record StopView(
            @NotNull UUID id, @NotNull UUID townId, @NotNull String townEn, String townTa, String townSi, @NotNull String name,
            @NotNull Double latitude, @NotNull Double longitude, @NotNull PositionSource positionSource, @NotNull Boolean active) {}

    @Schema(name = "AdminPlace")
    record AdminPlaceView(
            @NotNull UUID id, @NotNull PlaceType type, @NotNull UUID parentId, @NotNull String parentName, @NotNull String nameEn,
            String nameTa, String nameSi, @NotNull String aliases, @NotNull Double latitude, @NotNull Double longitude,
            @NotNull PositionSource positionSource, @NotNull Boolean featured, @NotNull Boolean active, String companyName) {}

    @Schema(name = "PlaceArea")
    record AreaView(@NotNull UUID id, @NotNull String type, @NotNull String name) {}

    @Schema(name = "AdminPlaceList")
    record AdminPlaces(@NotNull List<AdminPlaceView> places, @NotNull List<AreaView> areas) {}

    @Schema(name = "PlaceInput")
    record PlaceInput(
            @NotNull PlaceType type, @NotNull UUID parentId, @NotBlank @Size(max = 100) String nameEn, @Size(max = 100) String nameTa,
            @Size(max = 100) String nameSi, @Size(max = 200) String aliases,
            @NotNull @DecimalMin("5.8") @DecimalMax("10.0") Double latitude,
            @NotNull @DecimalMin("79.4") @DecimalMax("82.0") Double longitude,
            @NotNull Boolean positionChecked, @NotNull Boolean featured, @NotNull Boolean active) {}
}
