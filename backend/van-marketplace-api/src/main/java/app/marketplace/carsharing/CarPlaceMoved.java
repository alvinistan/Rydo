package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.util.UUID;

/**
 * A passenger has asked for another place, or the owner has answered. Published inside the transaction.
 *
 * @param accepted empty for a new request, which goes to the owner
 */
public record CarPlaceMoved(UUID receiverUserId, UUID tripId, Places.Name place, Places.Name from, Places.Name to, int extraKm, int extraMinutes, Boolean accepted) {

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }

    public String place(String language) {
        return CarBookingConfirmed.name(place, language);
    }
}
