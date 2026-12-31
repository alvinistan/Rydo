package app.marketplace.payments;

import java.math.BigDecimal;
import java.util.UUID;

/** The driver or the company took cash from a passenger. */
public record CashCollected(
        UUID passengerUserId, UUID bookingId, String bookingReference, String company, BigDecimal amount, String receipt, BigDecimal outstanding) {}
