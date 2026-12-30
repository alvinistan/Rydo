package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.util.UUID;

/**
 * A paid booking has ended before the trip, and this part of the fare goes back. Published inside the transaction that ends it.
 *
 * @param refund between nothing and the whole fare
 * @param cash   the passenger wanted to pay the driver, so nothing was paid and nothing is kept
 */
public record BookingCancelled(
        UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, BigDecimal fare, BigDecimal refund, boolean cash, UUID commissionRuleId, Reason reason) {

    /** The company of the trip. */
    public UUID ownerId() {
        return trip.ownerId();
    }

    public enum Reason { PASSENGER_CANCELLED, MOVE_REFUSED, TRIP_CANCELLED }
}
