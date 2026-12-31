package app.marketplace.bookings;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * A passenger who wanted to pay the driver did not come, and the trip is over. Nobody pays, so nobody earns anything.
 * Published inside the transaction.
 */
public record CashDropped(UUID bookingId, UUID ownerId, BigDecimal fare, UUID commissionRuleId) {}
