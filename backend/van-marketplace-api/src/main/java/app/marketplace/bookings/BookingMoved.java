package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * A paid booking travels on another trip now, with other seats. Published inside the transaction that moves it.
 *
 * @param answerBy until when the passenger can say no, or null when the passenger chose this trip
 */
public record BookingMoved(
        UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, Instant pickupAt, List<BookingConfirmed.Traveller> travellers,
        Instant answerBy, Money money) {

    /** The company of the new trip. */
    public UUID ownerId() {
        return trip.ownerId();
    }

    /** What the company of the new trip gets, and what is then left. */
    public record Money(UUID moveId, UUID fromOwnerId, BigDecimal receives, BigDecimal difference, UUID commissionRuleId) {}
}
