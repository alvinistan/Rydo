package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** A booking has been paid and its seats are sold. Published inside the transaction that confirms it. */
public record BookingConfirmed(
        UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, Instant pickupAt, List<Traveller> travellers, BigDecimal fare,
        boolean cash, UUID commissionRuleId) {

    /** The company of the trip. */
    public UUID ownerId() {
        return trip.ownerId();
    }

    /** The seat is empty for the one person who books the whole van. */
    public record Traveller(UUID id, Integer seatNo, String seat) {}
}
