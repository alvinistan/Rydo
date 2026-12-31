package app.marketplace.privatehire;

import java.math.BigDecimal;
import java.util.UUID;

/** A company asks a passenger to approve an extra charge. */
public record ChargeAsked(UUID passengerUserId, UUID bookingId, String bookingReference, String company, BigDecimal amount) {}
