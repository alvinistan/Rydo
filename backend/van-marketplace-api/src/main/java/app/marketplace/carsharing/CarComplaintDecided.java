package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * Money goes back to a passenger after a complaint about a shared car. Published inside the transaction of the decision.
 *
 * @param byOwner it is taken off the next payout of the owner, otherwise the platform pays
 */
public record CarComplaintDecided(
        String reference, UUID passengerUserId, UUID ownerUserId, Places.Name from, Places.Name to, Instant departsAt, BigDecimal amount, boolean byOwner) {

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
