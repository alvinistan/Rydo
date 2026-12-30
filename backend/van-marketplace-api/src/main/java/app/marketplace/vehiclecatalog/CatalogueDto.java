package app.marketplace.vehiclecatalog;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** What the catalogue API sends and accepts. */
final class CatalogueDto {

    private static final String CODE = "[A-Z][A-Z0-9_]{1,39}";

    private CatalogueDto() {}

    @Schema(name = "VehicleBrand")
    record BrandView(@NotNull UUID id, @NotNull String name, @NotNull Boolean active) {
        static BrandView of(Brand b) {
            return new BrandView(b.id, b.name, b.active);
        }
    }

    @Schema(name = "VehicleModel")
    record ModelView(
            @NotNull UUID id, @NotNull UUID brandId, @NotNull String brandName, @NotNull String name,
            @NotNull List<String> aliases, @NotNull Boolean active) {
        static ModelView of(VehicleModel m) {
            return new ModelView(m.id, m.brand.id, m.brand.name, m.name, List.copyOf(m.localAliases), m.active);
        }
    }

    @Schema(name = "VehicleVariant")
    record VariantView(
            @NotNull UUID id, @NotNull UUID modelId, @NotNull String modelName, @NotNull String brandName,
            String modelCode, @NotNull String name, String bodyType, String roofType, UUID suggestedCategoryId,
            @Schema(description = "A hint only, without the driver. Never the capacity of a real vehicle.")
            Integer referencePassengerSeats,
            @NotNull CapacityStatus capacityStatus, @NotNull Boolean codeVerified, String sourceNote,
            @NotNull Boolean active) {
        static VariantView of(Variant v) {
            return new VariantView(
                    v.id, v.model.id, v.model.name, v.model.brand.name, v.modelCode, v.name, v.bodyType, v.roofType,
                    v.suggestedCategory == null ? null : v.suggestedCategory.id,
                    v.referencePassengerSeats == null ? null : v.referencePassengerSeats.intValue(),
                    v.capacityStatus, v.codeVerified, v.sourceNote, v.active);
        }
    }

    @Schema(name = "VehicleCategory")
    record CategoryView(
            @NotNull UUID id, @NotNull String code, @NotNull String name, String nameTa, String nameSi,
            @NotNull Integer minPassengerSeats, @NotNull Integer maxPassengerSeats, @NotNull Integer sortOrder,
            @NotNull Boolean active) {
        static CategoryView of(Category c) {
            return new CategoryView(
                    c.id, c.code, c.name, c.nameTa, c.nameSi, (int) c.minPassengerSeats, (int) c.maxPassengerSeats,
                    (int) c.sortOrder, c.active);
        }
    }

    @Schema(name = "VehicleFeature")
    record FeatureView(
            @NotNull UUID id, @NotNull String code, @NotNull Feature.Group group, @NotNull String name, String nameTa,
            String nameSi, @NotNull Feature.ValueType valueType, @NotNull Boolean active) {
        static FeatureView of(Feature f) {
            return new FeatureView(f.id, f.code, f.featureGroup, f.name, f.nameTa, f.nameSi, f.valueType, f.active);
        }
    }

    @Schema(name = "VehicleCatalogue", description = "Everything, also what is switched off")
    record CatalogueView(
            @NotNull List<BrandView> brands, @NotNull List<ModelView> models, @NotNull List<VariantView> variants,
            @NotNull List<CategoryView> categories, @NotNull List<FeatureView> features) {}

    @Schema(name = "VehicleBrandInput")
    record BrandInput(@NotBlank @Size(max = 60) String name, @NotNull Boolean active) {}

    @Schema(name = "VehicleModelInput")
    record ModelInput(
            @NotNull UUID brandId, @NotBlank @Size(max = 60) String name,
            @NotNull @Size(max = 20) List<@NotBlank @Size(max = 60) String> aliases, @NotNull Boolean active) {}

    @Schema(name = "VehicleVariantInput")
    record VariantInput(
            @NotNull UUID modelId, @Size(max = 30) String modelCode, @NotBlank @Size(max = 60) String name,
            @Size(max = 60) String bodyType, @Size(max = 60) String roofType, UUID suggestedCategoryId,
            @Min(1) @Max(60) Integer referencePassengerSeats, @NotNull CapacityStatus capacityStatus,
            @NotNull Boolean codeVerified, @Size(max = 500) String sourceNote, @NotNull Boolean active) {}

    @Schema(name = "VehicleCategoryInput")
    record CategoryInput(
            @NotNull @Pattern(regexp = CODE) String code, @NotBlank @Size(max = 60) String name,
            @Size(max = 60) String nameTa, @Size(max = 60) String nameSi,
            @NotNull @Min(1) @Max(100) Integer minPassengerSeats, @NotNull @Min(1) @Max(100) Integer maxPassengerSeats,
            @NotNull @Min(0) @Max(1000) Integer sortOrder, @NotNull Boolean active) {}

    @Schema(name = "VehicleFeatureInput")
    record FeatureInput(
            @NotNull @Pattern(regexp = CODE) String code, @NotNull Feature.Group group,
            @NotBlank @Size(max = 60) String name, @Size(max = 60) String nameTa, @Size(max = 60) String nameSi,
            @NotNull Feature.ValueType valueType, @NotNull Boolean active) {}
}
