package app.marketplace.vehiclecatalog;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

@Entity
@Table(name = "vehicle_brands")
class Brand {
    @Id
    @GeneratedValue
    UUID id;

    String name;
    boolean active;
}
