package app.marketplace.vehicles;

import app.marketplace.common.files.DocumentView;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

public final class VehicleDto {

    private VehicleDto() {}

    @Schema(name = "VehicleDocumentType")
    enum DocumentType {
        REGISTRATION(false), INSURANCE(true), REVENUE_LICENCE(true), FITNESS(true), PASSENGER_PERMIT(true), OTHER(false);

        final boolean ends;

        DocumentType(boolean ends) {
            this.ends = ends;
        }
    }

    @Schema(name = "VehiclePhotoView")
    public enum PhotoView { FRONT, BACK, LEFT, RIGHT, INSIDE_FRONT, INSIDE_SEATS }

    @Schema(name = "OperatingStatus")
    enum OperatingStatus { ACTIVE, UNAVAILABLE }

    @Schema(name = "VehicleInput")
    record Input(
            @NotNull UUID variantId, @NotBlank @Size(max = 20) String registrationNumber, @NotNull @Min(1950) @Max(2100) Integer manufactureYear,
            @Schema(description = "From the registration, without the driver") @NotNull @Min(1) @Max(60) Integer passengerSeats,
            @NotNull Boolean airConditioned, @Size(max = 30) String fuelType, @Size(max = 30) String transmission, @Size(max = 30) String colour,
            @Min(0) @Max(100) Integer luggagePieces, @Size(max = 200) String luggageNote,
            @Schema(description = "Feature id and value. The value is true for features without a number or text") @NotNull @Size(max = 60)
            Map<UUID, @NotBlank String> features,
            @Schema(description = "Where the seats are to begin with. Without it a new vehicle gets STANDARD, and a saved one keeps its layout")
            SeatPlan.Template seatTemplate) {}

    @Schema(name = "SeatTemplateView")
    record TemplateView(@NotNull SeatPlan.Template template, @NotNull List<Seat> seats) {}

    @Schema(name = "SeatLayoutVersion", description = "A layout that the vehicle has or had")
    public record LayoutVersion(
            @NotNull Integer version, @NotNull Instant at, @Schema(description = "Missing when nobody is known") String by, @NotNull SeatPlan.Template template,
            @NotNull List<Seat> seats) {}

    @Schema(name = "VehicleSeat")
    public record Seat(@NotNull String label, @NotNull Integer row, @NotNull Integer column, @NotNull String kind) {}

    @Schema(name = "SeatLayoutInput", description = "The driver sits in row 1, column 4")
    record LayoutInput(@NotEmpty @Size(max = 60) List<SeatPlan.@NotNull @Valid Place> seats) {}

    @Schema(name = "OperatingStatusInput")
    record StatusInput(@NotNull OperatingStatus status) {}

    @Schema(name = "VehicleDriver")
    public record DriverView(
            @NotNull UUID id, @NotNull UUID driverId, @NotNull String name, @NotNull String role, @NotNull Instant from, Instant until,
            @Schema(description = "Between the two dates now") @NotNull Boolean current, @NotNull Boolean canDrive) {}

    @Schema(name = "VehicleDriverInput")
    record AssignInput(
            @NotNull UUID driverId, @Schema(description = "The first day. Without it, from now") LocalDate from,
            @Schema(description = "The last day, for a backup driver") LocalDate until) {}

    @Schema(name = "Vehicle")
    public record View(
            @NotNull UUID id, @NotNull UUID companyId, @NotNull UUID variantId, @NotNull String title, String modelCode, @NotNull String variant,
            String bodyType, String roofType, @NotNull UUID categoryId, @NotNull String registrationNumber, @NotNull Integer manufactureYear,
            @NotNull Integer declaredSeats, @Schema(description = "What the registration shows, without the driver") Integer documentSeats,
            @Schema(description = "Confirmed by an admin. Never more are sold") Integer verifiedSeats, @NotNull Boolean airConditioned,
            String fuelType, String transmission, String colour, Integer luggagePieces, String luggageNote, @NotNull Map<UUID, String> features,
            @Schema(allowableValues = {"DRAFT", "PENDING", "MORE_INFO", "VERIFIED", "REJECTED"}) @NotNull String verificationStatus,
            @Schema(allowableValues = {"ACTIVE", "UNAVAILABLE", "SUSPENDED", "RETIRED"}) @NotNull String operatingStatus,
            @Schema(description = "New papers of an approved vehicle wait for a check") @NotNull Boolean renewal,
            @Schema(description = "What the last check said") String message, Instant submittedAt, @NotNull List<Seat> seats,
            @Schema(description = "What the layout looks like") @NotNull SeatPlan.Template seatTemplate,
            @NotNull List<DocumentView> documents, @Schema(description = "Papers that are still needed") @NotNull Set<String> missingDocuments,
            @NotNull Set<PhotoView> photos, @Schema(description = "Main and backup drivers, also earlier ones") @NotNull List<DriverView> drivers,
            @Schema(description = "Approved, in use and with valid insurance and revenue licence today") @NotNull Boolean canTravel) {}
}
