package app.marketplace.drivers;

import app.marketplace.common.CheckOutcome;
import java.util.UUID;

/**
 * An admin has decided about the papers of a driver.
 *
 * @param userId  null while the driver has never logged in
 * @param message what the admin wrote, or null
 */
public record DriverChecked(UUID driverId, UUID ownerId, UUID userId, String name, CheckOutcome outcome, String message) {}
