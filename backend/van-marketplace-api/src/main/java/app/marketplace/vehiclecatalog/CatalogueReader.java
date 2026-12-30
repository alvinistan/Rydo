package app.marketplace.vehiclecatalog;

import app.marketplace.vehiclecatalog.CatalogueDto.BrandView;
import app.marketplace.vehiclecatalog.CatalogueDto.CatalogueView;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryView;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureView;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelView;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantView;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Reads the catalogue. It holds a few hundred rows, so lists are complete and are searched in memory. */
@Service
@Transactional(readOnly = true)
class CatalogueReader {

    private final BrandRepository brands;
    private final ModelRepository models;
    private final VariantRepository variants;
    private final CategoryRepository categories;
    private final FeatureRepository features;

    CatalogueReader(
            BrandRepository brands, ModelRepository models, VariantRepository variants, CategoryRepository categories,
            FeatureRepository features) {
        this.brands = brands;
        this.models = models;
        this.variants = variants;
        this.categories = categories;
        this.features = features;
    }

    CatalogueView everything() {
        return new CatalogueView(
                brands.findAllByOrderByName().stream().map(BrandView::of).toList(),
                models.findAllByOrderByBrandNameAscNameAsc().stream().map(ModelView::of).toList(),
                variants.findAllByOrderByModelBrandNameAscModelNameAscModelCodeAscNameAsc().stream()
                        .map(VariantView::of).toList(),
                categories.findAllByOrderBySortOrderAscCodeAsc().stream().map(CategoryView::of).toList(),
                features.findAllByOrderByFeatureGroupAscNameAsc().stream().map(FeatureView::of).toList());
    }

    List<BrandView> activeBrands() {
        return brands.findAllByOrderByName().stream().filter(b -> b.active).map(BrandView::of).toList();
    }

    List<ModelView> activeModels(UUID brandId) {
        return models.findAllByOrderByBrandNameAscNameAsc().stream()
                .filter(CatalogueReader::isActive)
                .filter(m -> brandId == null || m.brand.id.equals(brandId))
                .map(ModelView::of)
                .toList();
    }

    /** Every word of the search must appear in the brand, model, alias, code or variant name. */
    List<VariantView> activeVariants(UUID modelId, String search) {
        var words = search == null ? List.<String>of() : Arrays.stream(search.trim().split("\\s+")).map(CatalogueReader::plain).toList();
        return variants.findAllByOrderByModelBrandNameAscModelNameAscModelCodeAscNameAsc().stream()
                .filter(v -> v.active && isActive(v.model))
                .filter(v -> modelId == null || v.model.id.equals(modelId))
                .filter(v -> words.stream().allMatch(plain(text(v))::contains))
                .map(VariantView::of)
                .toList();
    }

    List<CategoryView> activeCategories() {
        return categories.findAllByOrderBySortOrderAscCodeAsc().stream().filter(c -> c.active).map(CategoryView::of).toList();
    }

    List<FeatureView> activeFeatures() {
        return features.findAllByOrderByFeatureGroupAscNameAsc().stream().filter(f -> f.active).map(FeatureView::of).toList();
    }

    private static boolean isActive(VehicleModel model) {
        return model.active && model.brand.active;
    }

    private static String text(Variant v) {
        return String.join("|", v.model.brand.name, v.model.name, String.join("|", v.model.localAliases),
                v.modelCode == null ? "" : v.modelCode, v.name);
    }

    /** "Wagon R", "wagonr" and "WAGON-R" are the same to a person who searches. */
    private static String plain(String text) {
        return text.toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}\\p{M}|]", "");
    }
}
