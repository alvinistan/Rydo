package app.marketplace.vehicleverification;

import app.marketplace.common.CheckOutcome;
import java.util.UUID;

/** An admin has decided about a vehicle. {@code message} is what the admin wrote, or null. */
public record VehicleChecked(UUID vehicleId, UUID ownerId, String registrationNumber, CheckOutcome outcome, String message) {}
