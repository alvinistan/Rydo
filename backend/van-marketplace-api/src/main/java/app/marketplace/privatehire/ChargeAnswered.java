package app.marketplace.privatehire;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * The passenger agreed to an extra charge or refused it.
 *
 * @param driverUserId who asked, when that was not the company itself
 */
public record ChargeAnswered(UUID ownerId, UUID driverUserId, UUID tripId, String bookingReference, BigDecimal amount, boolean agreed) {}
