package app.marketplace.payments;

import java.math.BigDecimal;
import java.util.UUID;

/** A company that collects money. Each one gets its own class; the rest of the platform does not know which it is. */
interface PaymentProvider {

    /** @param checkoutUrl where the passenger pays, or null when the app shows the test page */
    record Checkout(String reference, String checkoutUrl) {}

    /** A message whose signature is right. @param eventId stays the same when the provider repeats the message */
    record Event(String eventId, UUID paymentId, boolean paid, BigDecimal amount, String currency) {}

    /** The last part of the webhook address. */
    String name();

    Checkout start(UUID paymentId, BigDecimal amount);

    /** @throws app.marketplace.common.error.ApiException if the message does not come from the provider */
    Event read(String body, String signature);
}
