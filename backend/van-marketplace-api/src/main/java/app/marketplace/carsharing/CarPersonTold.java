package app.marketplace.carsharing;

import java.util.UUID;

/**
 * The team wrote to somebody after reports. Published inside the transaction that saves it.
 *
 * @param text what the person reads, or null when the person may book again
 */
public record CarPersonTold(UUID userId, boolean asOwner, What what, String text) {

    public enum What { WARNED, BARRED, ALLOWED }
}
