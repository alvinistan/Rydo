package app.marketplace.payments;

import java.math.BigDecimal;
import java.util.UUID;

/** What payments need to know about bookings of Car Sharing. That service has its own bookings and uses the same payments. */
public interface CarBookingPayments {

    enum Confirmation { CONFIRMED, ALREADY_CONFIRMED, NOT_POSSIBLE }

    /** What the person who is logged in still has to pay for this booking. */
    BigDecimal due(UUID bookingId);

    /** The payment is already marked as successful. If this is not possible, the money has to go back. */
    Confirmation confirm(UUID bookingId);

    /** True if the booking belongs to the person who is logged in. */
    boolean isOwn(UUID bookingId);
}
