package app.marketplace.vehiclecatalog;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

@Entity
@Table(name = "vehicle_categories")
class Category {
    @Id
    @GeneratedValue
    UUID id;

    String code;
    String name;
    String nameTa;
    String nameSi;
    short minPassengerSeats;
    short maxPassengerSeats;
    short sortOrder;
    boolean active;
}
