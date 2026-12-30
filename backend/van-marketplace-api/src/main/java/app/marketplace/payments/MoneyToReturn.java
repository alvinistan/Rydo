package app.marketplace.payments;

import java.math.BigDecimal;
import java.util.UUID;

/** Money has arrived that pays for nothing, so it goes back. Published inside the transaction that records it. */
public record MoneyToReturn(UUID paymentId, UUID bookingId, BigDecimal amount, Reason reason) {

    public enum Reason { PAID_TWICE, PAID_TOO_LATE, WRONG_AMOUNT }
}
