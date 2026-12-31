package app.marketplace.common.files;

import java.time.LocalDate;
import java.util.UUID;

/**
 * An approved paper of a driver or a vehicle ends soon and no newer one is approved.
 *
 * @param parentId the driver or the vehicle
 * @param name     the name of the driver or the number plate
 * @param once     the same for the same reminder, because the job runs again and again
 */
public record PaperEnding(Of of, UUID ownerId, UUID parentId, String name, LocalDate on, String once) {

    public enum Of { DRIVER, VEHICLE }
}
