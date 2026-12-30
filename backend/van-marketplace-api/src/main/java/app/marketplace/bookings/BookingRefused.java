package app.marketplace.bookings;

import java.math.BigDecimal;
import java.util.UUID;

/** A passenger did not want to travel on the other trip, so this part of the fare goes back. Published inside the transaction. */
public record BookingRefused(UUID bookingId, String reference, UUID passengerUserId, BigDecimal refund) {}
