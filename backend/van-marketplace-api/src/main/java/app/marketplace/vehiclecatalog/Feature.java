package app.marketplace.vehiclecatalog;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

@Entity
@Table(name = "vehicle_features")
class Feature {
    @Id
    @GeneratedValue
    UUID id;

    String code;

    @Enumerated(EnumType.STRING)
    Group featureGroup;

    String name;
    String nameTa;
    String nameSi;

    @Enumerated(EnumType.STRING)
    ValueType valueType;

    boolean active;

    enum Group { CLIMATE, COMFORT, SAFETY, DRIVING, CONNECTIVITY, PASSENGER }

    enum ValueType { BOOLEAN, NUMBER, TEXT }
}
