package app.marketplace.vehiclecatalog;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

interface BrandRepository extends JpaRepository<Brand, UUID> {
    List<Brand> findAllByOrderByName();
}

interface ModelRepository extends JpaRepository<VehicleModel, UUID> {
    @EntityGraph(attributePaths = "brand")
    List<VehicleModel> findAllByOrderByBrandNameAscNameAsc();
}

interface VariantRepository extends JpaRepository<Variant, UUID> {
    @EntityGraph(attributePaths = {"model", "model.brand"})
    List<Variant> findAllByOrderByModelBrandNameAscModelNameAscModelCodeAscNameAsc();
}

interface CategoryRepository extends JpaRepository<Category, UUID> {
    List<Category> findAllByOrderBySortOrderAscCodeAsc();
}

interface FeatureRepository extends JpaRepository<Feature, UUID> {
    List<Feature> findAllByOrderByFeatureGroupAscNameAsc();
}
