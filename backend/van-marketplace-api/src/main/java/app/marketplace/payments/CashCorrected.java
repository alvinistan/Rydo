package app.marketplace.payments;

import java.math.BigDecimal;
import java.util.UUID;

/** The company took back a wrong record of cash. */
public record CashCorrected(
        UUID passengerUserId, UUID bookingId, String bookingReference, String company, BigDecimal amount, String receipt, BigDecimal outstanding) {}
