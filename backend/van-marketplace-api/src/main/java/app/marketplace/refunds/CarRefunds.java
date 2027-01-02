package app.marketplace.refunds;

import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** For Car Sharing, which ends its bookings itself and keeps its own money records. */
@Service
public class CarRefunds {

    public enum Reason { PASSENGER_CANCELLED, TRIP_CANCELLED, TEAM_CANCELLED }

    private final Refunds refunds;

    CarRefunds(Refunds refunds) {
        this.refunds = refunds;
    }

    /**
     * Sends back a part of what was paid for a confirmed booking, inside the transaction that ends it.
     *
     * @return the number of the refund, for the money records
     */
    public UUID send(UUID bookingId, BigDecimal amount, Reason reason) {
        return refunds.ofCar(bookingId, amount, RefundDto.Reason.valueOf(reason.name()));
    }
}
