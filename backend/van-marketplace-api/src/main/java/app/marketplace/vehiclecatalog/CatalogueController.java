package app.marketplace.vehiclecatalog;

import app.marketplace.vehiclecatalog.CatalogueDto.BrandView;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryView;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureView;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelView;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** For search filters and vehicle registration. Shows only what is switched on. */
@RestController
@RequestMapping("/api/v1/vehicle-catalogue")
@Tag(name = "Vehicle catalogue")
class CatalogueController {

    private final CatalogueReader catalogue;

    CatalogueController(CatalogueReader catalogue) {
        this.catalogue = catalogue;
    }

    @GetMapping("/brands")
    @Operation(operationId = "listVehicleBrands", summary = "Brands, by name")
    ResponseEntity<List<BrandView>> brands() {
        return cached(catalogue.activeBrands());
    }

    @GetMapping("/models")
    @Operation(operationId = "listVehicleModels", summary = "Models, of one brand or of all")
    ResponseEntity<List<ModelView>> models(@RequestParam(required = false) UUID brandId) {
        return cached(catalogue.activeModels(brandId));
    }

    @GetMapping("/variants")
    @Operation(operationId = "listVehicleVariants", summary = "Model codes and variants, by model or by search words")
    ResponseEntity<List<VariantView>> variants(
            @RequestParam(required = false) UUID modelId, @RequestParam(required = false) String q) {
        return cached(catalogue.activeVariants(modelId, q));
    }

    @GetMapping("/categories")
    @Operation(operationId = "listVehicleCategories", summary = "Search categories, smallest first")
    ResponseEntity<List<CategoryView>> categories() {
        return cached(catalogue.activeCategories());
    }

    @GetMapping("/features")
    @Operation(operationId = "listVehicleFeatures", summary = "Features that a vehicle can have")
    ResponseEntity<List<FeatureView>> features() {
        return cached(catalogue.activeFeatures());
    }

    private static <T> ResponseEntity<T> cached(T body) {
        return ResponseEntity.ok().cacheControl(CacheControl.maxAge(Duration.ofMinutes(5)).cachePublic()).body(body);
    }
}
