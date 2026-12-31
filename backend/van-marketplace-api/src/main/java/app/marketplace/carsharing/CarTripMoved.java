package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.util.UUID;

/**
 * A shared car has left or arrived, for one passenger. Published inside the transaction.
 *
 * @param arrived false when it has just started
 */
public record CarTripMoved(String reference, UUID passengerUserId, Places.Name from, Places.Name to, String registrationNumber, boolean arrived) {

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
