package app.marketplace.bookings;

import java.util.Collection;
import java.util.UUID;

/**
 * Nothing about these paid bookings can change any more, because their trip is over. Some of them may have been cancelled earlier.
 * Published inside the transaction that ends the trip.
 */
public record BookingsFinished(Collection<UUID> bookingIds) {}
