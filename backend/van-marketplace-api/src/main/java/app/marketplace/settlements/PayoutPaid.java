package app.marketplace.settlements;

import java.math.BigDecimal;
import java.util.UUID;

/** The bank has confirmed the money for a company. */
public record PayoutPaid(UUID ownerId, BigDecimal amount, String account) {}
