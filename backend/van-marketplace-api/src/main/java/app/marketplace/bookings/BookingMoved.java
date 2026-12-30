package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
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
        Instant answerBy) {}
