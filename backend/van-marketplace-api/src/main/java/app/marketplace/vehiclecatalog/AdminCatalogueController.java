package app.marketplace.vehiclecatalog;

import app.marketplace.vehiclecatalog.CatalogueDto.BrandInput;
import app.marketplace.vehiclecatalog.CatalogueDto.BrandView;
import app.marketplace.vehiclecatalog.CatalogueDto.CatalogueView;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryInput;
import app.marketplace.vehiclecatalog.CatalogueDto.CategoryView;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureInput;
import app.marketplace.vehiclecatalog.CatalogueDto.FeatureView;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelInput;
import app.marketplace.vehiclecatalog.CatalogueDto.ModelView;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantInput;
import app.marketplace.vehiclecatalog.CatalogueDto.VariantView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/vehicle-catalogue")
@Tag(name = "Vehicle catalogue, admin")
class AdminCatalogueController {

    private final CatalogueReader catalogue;
    private final CatalogueEditor editor;

    AdminCatalogueController(CatalogueReader catalogue, CatalogueEditor editor) {
        this.catalogue = catalogue;
        this.editor = editor;
    }

    @GetMapping
    @Operation(operationId = "getVehicleCatalogue", summary = "The whole catalogue, also what is switched off")
    CatalogueView everything() {
        return catalogue.everything();
    }

    @PostMapping("/brands")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createVehicleBrand", summary = "Add a brand")
    BrandView createBrand(@Valid @RequestBody BrandInput input) {
        return editor.saveBrand(null, input);
    }

    @PutMapping("/brands/{id}")
    @Operation(operationId = "updateVehicleBrand", summary = "Change a brand or switch it off")
    BrandView updateBrand(@PathVariable UUID id, @Valid @RequestBody BrandInput input) {
        return editor.saveBrand(id, input);
    }

    @PostMapping("/models")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createVehicleModel", summary = "Add a model")
    ModelView createModel(@Valid @RequestBody ModelInput input) {
        return editor.saveModel(null, input);
    }

    @PutMapping("/models/{id}")
    @Operation(operationId = "updateVehicleModel", summary = "Change a model or switch it off")
    ModelView updateModel(@PathVariable UUID id, @Valid @RequestBody ModelInput input) {
        return editor.saveModel(id, input);
    }

    @PostMapping("/variants")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createVehicleVariant", summary = "Add a variant")
    VariantView createVariant(@Valid @RequestBody VariantInput input) {
        return editor.saveVariant(null, input);
    }

    @PutMapping("/variants/{id}")
    @Operation(operationId = "updateVehicleVariant", summary = "Change a variant or switch it off")
    VariantView updateVariant(@PathVariable UUID id, @Valid @RequestBody VariantInput input) {
        return editor.saveVariant(id, input);
    }

    @PostMapping("/categories")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createVehicleCategory", summary = "Add a category")
    CategoryView createCategory(@Valid @RequestBody CategoryInput input) {
        return editor.saveCategory(null, input);
    }

    @PutMapping("/categories/{id}")
    @Operation(operationId = "updateVehicleCategory", summary = "Change a category or switch it off")
    CategoryView updateCategory(@PathVariable UUID id, @Valid @RequestBody CategoryInput input) {
        return editor.saveCategory(id, input);
    }

    @PostMapping("/features")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createVehicleFeature", summary = "Add a feature")
    FeatureView createFeature(@Valid @RequestBody FeatureInput input) {
        return editor.saveFeature(null, input);
    }

    @PutMapping("/features/{id}")
    @Operation(operationId = "updateVehicleFeature", summary = "Change a feature or switch it off")
    FeatureView updateFeature(@PathVariable UUID id, @Valid @RequestBody FeatureInput input) {
        return editor.saveFeature(id, input);
    }
}
