package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.util.UUID;

/**
 * The driver or the company recorded that nobody of this booking came. Published inside the transaction, so a listener that knows
 * better can stop it. While the trip is on the road it can still be taken back.
 */
public record BookingMissed(UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, boolean cash) {}
