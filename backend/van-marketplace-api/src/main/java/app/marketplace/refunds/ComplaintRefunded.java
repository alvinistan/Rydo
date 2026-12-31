package app.marketplace.refunds;

import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.util.UUID;

/**
 * An admin decided that money goes back after a complaint. Published inside the transaction of the decision.
 *
 * @param trip the trip that the passenger made. Its company pays when byCompany is true, otherwise the platform does
 */
public record ComplaintRefunded(
        UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, UUID commissionRuleId, BigDecimal amount, boolean byCompany) {

    /** @return the company that pays, or null when the platform does */
    public UUID payingCompany() {
        return byCompany ? trip.ownerId() : null;
    }
}
