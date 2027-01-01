package app.marketplace.refunds;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * An admin decided that money goes back after a complaint about a shared car. Published inside the transaction of the decision.
 *
 * @param byOwner the owner of the car pays, otherwise the platform does
 */
public record CarComplaintRefunded(UUID csBookingId, UUID refundId, BigDecimal amount, boolean byOwner) {}
