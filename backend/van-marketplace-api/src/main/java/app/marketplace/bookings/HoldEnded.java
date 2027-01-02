package app.marketplace.bookings;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * A held ticket is used for another trip or paid out. Until then nobody earned anything from its booking.
 *
 * @param ownerId  the company of the first trip
 * @param back     what the passenger takes along or gets back: the whole fare when the ticket was used
 * @param refunded true when this money goes back to the passenger
 */
public record HoldEnded(UUID bookingId, UUID ownerId, BigDecimal fare, BigDecimal back, boolean refunded, UUID commissionRuleId) {}
