package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** A passenger keeps a paid ticket for another date. Published inside the transaction that ends its booking. */
public record TicketHeld(
        UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, String token, BigDecimal value, Instant validUntil) {}
