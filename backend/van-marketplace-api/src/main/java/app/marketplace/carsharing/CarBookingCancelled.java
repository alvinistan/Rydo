package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A paid booking of a shared car has ended before the trip. Published inside the transaction that ends it.
 *
 * @param byOwner true when the owner cancelled the whole trip
 * @param refund what the passenger gets back
 */
public record CarBookingCancelled(
        String reference, UUID passengerUserId, UUID ownerUserId, Places.Name from, Places.Name to, Instant departsAt, String seats, BigDecimal refund, boolean byOwner) {

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
