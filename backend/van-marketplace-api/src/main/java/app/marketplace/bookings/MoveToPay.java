package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Our team prepared a move to a more expensive trip. It happens when the passenger has paid the rest. */
public record MoveToPay(UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, BigDecimal rest, Instant until) {}
