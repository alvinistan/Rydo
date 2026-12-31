package app.marketplace.refunds;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * Money is back with a passenger.
 *
 * @param bookingId null for a booking of a shared car
 */
public record RefundPaid(UUID passengerUserId, UUID bookingId, String reference, BigDecimal amount) {}
