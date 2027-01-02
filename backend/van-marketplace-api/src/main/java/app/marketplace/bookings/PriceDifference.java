package app.marketplace.bookings;

import java.math.BigDecimal;
import java.util.UUID;

/** A passenger moved to a cheaper trip, so this part of what was paid goes back. Published inside the transaction that moves the passenger. */
public record PriceDifference(UUID bookingId, BigDecimal amount) {}
