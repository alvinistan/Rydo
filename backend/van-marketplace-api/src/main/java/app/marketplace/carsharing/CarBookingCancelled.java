package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A paid booking of a shared car has ended before the trip. Published inside the transaction that ends it.
 *
 * @param by the passenger gives up the seats of the booking. The owner and the team cancel the whole trip,
 *     and the team can also cancel one booking
 * @param refund what the passenger gets back
 */
public record CarBookingCancelled(
        String reference, UUID passengerUserId, UUID ownerUserId, Places.Name from, Places.Name to, Instant departsAt, String seats, BigDecimal refund, By by) {

    public enum By { PASSENGER, OWNER, TEAM, TEAM_ONE_BOOKING }

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
