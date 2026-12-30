package app.marketplace.vehicles;

import java.util.UUID;

/** A company sent a vehicle for checking. */
public record VehicleSubmitted(UUID vehicleId, String fromStatus, int declaredSeats) {}
