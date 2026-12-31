package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.util.UUID;

/**
 * Somebody has rated the other person of a trip. Published inside the transaction.
 *
 * @param toOwner whether the person who was rated is the owner of the car
 * @param answer  true when both have written now, so both reviews can be seen
 */
public record CarReviewed(UUID receiverUserId, boolean toOwner, Places.Name from, Places.Name to, boolean answer) {

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
