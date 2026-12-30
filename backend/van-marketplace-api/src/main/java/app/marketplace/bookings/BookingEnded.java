package app.marketplace.bookings;

import java.util.UUID;

/** A booking was given up, or nobody paid it in time. Published inside the transaction that ends it. */
public record BookingEnded(UUID bookingId, UUID tripId) {}
