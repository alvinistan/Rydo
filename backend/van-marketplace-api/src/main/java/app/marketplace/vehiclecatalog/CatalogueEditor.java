package app.marketplace.vehiclecatalog;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.vehiclecatalog.CatalogueDto.BrandInput;
import app.marketplace.vehiclecatalog.CatalogueDto.BrandView;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryInput;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryView;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureInput;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureView;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelInput;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelView;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantInput;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantView;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.function.Function;
import java.util.function.Supplier;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Admin changes to the catalogue, each with its audit record. Nothing is deleted, because vehicles refer to it:
 * an entry is switched off instead. An id of null adds a new entry.
 */
@Service
@Transactional
class CatalogueEditor {

    private final BrandRepository brands;
    private final ModelRepository models;
    private final VariantRepository variants;
    private final CategoryRepository categories;
    private final FeatureRepository features;
    private final AuditRecorder audit;
    private final JsonMapper json;

    CatalogueEditor(
            BrandRepository brands, ModelRepository models, VariantRepository variants, CategoryRepository categories,
            FeatureRepository features, AuditRecorder audit, JsonMapper json) {
        this.brands = brands;
        this.models = models;
        this.variants = variants;
        this.categories = categories;
        this.features = features;
        this.audit = audit;
        this.json = json;
    }

    BrandView saveBrand(UUID id, BrandInput in) {
        return save("VEHICLE_BRAND", brands, id, Brand::new, BrandView::of, b -> b.id, b -> {
            b.name = in.name().trim();
            b.active = in.active();
        });
    }

    ModelView saveModel(UUID id, ModelInput in) {
        return save("VEHICLE_MODEL", models, id, VehicleModel::new, ModelView::of, m -> m.id, m -> {
            unchanged(m.brand == null ? null : m.brand.id, in.brandId(), "brandId");
            m.brand = find(brands, in.brandId());
            m.name = in.name().trim();
            m.localAliases = in.aliases().stream().map(String::trim).distinct().toList();
            m.active = in.active();
        });
    }

    VariantView saveVariant(UUID id, VariantInput in) {
        var note = trimToNull(in.sourceNote());
        var code = trimToNull(in.modelCode());
        if ((in.capacityStatus() == CapacityStatus.REFERENCE_ONLY) != (in.referencePassengerSeats() != null)) {
            throw invalid("CAPACITY_STATUS_MISMATCH", "A seat number needs the status REFERENCE_ONLY, and only that status has one.");
        }
        if (note == null && (in.referencePassengerSeats() != null || in.codeVerified())) {
            throw invalid("SOURCE_REQUIRED", "Record the source of the seat number or of the confirmed code.");
        }
        if (code == null && in.codeVerified()) {
            throw invalid("MODEL_CODE_REQUIRED", "There is no model code to confirm.");
        }
        return save("VEHICLE_VARIANT", variants, id, Variant::new, VariantView::of, v -> v.id, v -> {
            unchanged(v.model == null ? null : v.model.id, in.modelId(), "modelId");
            v.model = find(models, in.modelId());
            v.modelCode = code == null ? null : code.toUpperCase(Locale.ROOT);
            v.name = in.name().trim();
            v.bodyType = trimToNull(in.bodyType());
            v.roofType = trimToNull(in.roofType());
            v.suggestedCategory = in.suggestedCategoryId() == null ? null : find(categories, in.suggestedCategoryId());
            v.referencePassengerSeats = in.referencePassengerSeats() == null ? null : in.referencePassengerSeats().shortValue();
            v.capacityStatus = in.capacityStatus();
            v.codeVerified = in.codeVerified();
            v.sourceNote = note;
            v.active = in.active();
        });
    }

    CategoryView saveCategory(UUID id, CategoryInput in) {
        if (in.maxPassengerSeats() < in.minPassengerSeats()) {
            throw invalid("SEAT_RANGE_INVALID", "The highest seat number is below the lowest.");
        }
        return save("VEHICLE_CATEGORY", categories, id, Category::new, CategoryView::of, c -> c.id, c -> {
            unchanged(c.code, in.code(), "code");
            c.code = in.code();
            c.name = in.name().trim();
            c.nameTa = trimToNull(in.nameTa());
            c.nameSi = trimToNull(in.nameSi());
            c.minPassengerSeats = in.minPassengerSeats().shortValue();
            c.maxPassengerSeats = in.maxPassengerSeats().shortValue();
            c.sortOrder = in.sortOrder().shortValue();
            c.active = in.active();
        });
    }

    FeatureView saveFeature(UUID id, FeatureInput in) {
        return save("VEHICLE_FEATURE", features, id, Feature::new, FeatureView::of, f -> f.id, f -> {
            unchanged(f.code, in.code(), "code");
            unchanged(f.valueType, in.valueType(), "valueType");
            f.code = in.code();
            f.featureGroup = in.group();
            f.name = in.name().trim();
            f.nameTa = trimToNull(in.nameTa());
            f.nameSi = trimToNull(in.nameSi());
            f.valueType = in.valueType();
            f.active = in.active();
        });
    }

    private <E, V> V save(
            String type, JpaRepository<E, UUID> repository, UUID id, Supplier<E> create, Function<E, V> view,
            Function<E, UUID> idOf, Consumer<E> change) {
        var entity = id == null ? create.get() : find(repository, id);
        var before = id == null ? null : state(view.apply(entity));
        change.accept(entity);
        try {
            entity = repository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "CATALOGUE_DUPLICATE", "The catalogue already has this entry.");
        }
        var saved = view.apply(entity);
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", id == null ? "CREATE" : "UPDATE", type, idOf.apply(entity), before, state(saved)));
        return saved;
    }

    private Map<String, Object> state(Object view) {
        return json.convertValue(view, new TypeReference<>() {});
    }

    private static <E> E find(JpaRepository<E, UUID> repository, UUID id) {
        return repository.findById(id).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "CATALOGUE_ENTRY_NOT_FOUND", "The catalogue has no such entry."));
    }

    /** Vehicles already rely on these values, so they stay as they were created. */
    private static void unchanged(Object saved, Object given, String field) {
        if (saved != null && !saved.equals(given)) {
            throw invalid("FIELD_CANNOT_CHANGE", field + " cannot be changed. Add a new entry and switch this one off.");
        }
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    private static String trimToNull(String text) {
        return text == null || text.isBlank() ? null : text.trim();
    }
}
