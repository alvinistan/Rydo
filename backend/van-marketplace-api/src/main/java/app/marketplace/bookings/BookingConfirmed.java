package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** A booking has been paid and its seats are sold. Published inside the transaction that confirms it. */
public record BookingConfirmed(UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, Instant pickupAt, List<Traveller> travellers) {

    public record Traveller(UUID id, int seatNo, String seat) {}
}
