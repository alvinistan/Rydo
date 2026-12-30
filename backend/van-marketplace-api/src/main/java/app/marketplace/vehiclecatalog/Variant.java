package app.marketplace.vehiclecatalog;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * The seat number is a hint for people. No code may copy it to a vehicle.
 * References load at once: fields are read directly, which a lazy proxy does not support.
 */
@Entity
@Table(name = "vehicle_variants")
class Variant {
    @Id
    @GeneratedValue
    UUID id;

    @ManyToOne
    @JoinColumn(name = "model_id")
    VehicleModel model;

    String modelCode;
    String name;
    String bodyType;
    String roofType;

    @ManyToOne
    @JoinColumn(name = "suggested_category_id")
    Category suggestedCategory;

    Short referencePassengerSeats;

    @Enumerated(EnumType.STRING)
    CapacityStatus capacityStatus;

    boolean codeVerified;
    String sourceNote;
    boolean active;
}
