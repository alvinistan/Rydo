package app.marketplace.settlements;

import java.math.BigDecimal;
import java.util.UUID;

/** The bank has confirmed the money for a company or, when it is for shared trips, a car owner. */
public record PayoutPaid(UUID ownerId, boolean carSharing, BigDecimal amount, String account) {}
