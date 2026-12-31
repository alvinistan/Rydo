package app.marketplace.privatehire;

import java.math.BigDecimal;
import java.util.UUID;

/** The passenger agreed to an extra charge or refused it. */
public record ChargeAnswered(UUID ownerId, UUID tripId, String bookingReference, BigDecimal amount, boolean agreed) {}
