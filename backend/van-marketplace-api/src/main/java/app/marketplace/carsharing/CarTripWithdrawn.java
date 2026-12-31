package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.time.Instant;
import java.util.UUID;

/**
 * The team has decided about the trip of an owner. Published inside the transaction.
 *
 * @param reason the words of the team, or null when the trip is on sale again
 */
public record CarTripWithdrawn(UUID ownerUserId, Places.Name from, Places.Name to, Instant departsAt, Decision decision, String reason) {

    public enum Decision { OFF_SALE, ON_SALE, CANCELLED }

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
