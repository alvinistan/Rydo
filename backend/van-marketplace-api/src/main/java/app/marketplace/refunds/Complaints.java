package app.marketplace.refunds;

import app.marketplace.common.error.ApiException;
import app.marketplace.payments.PaidMoney;
import app.marketplace.refunds.RefundDto.Reason;
import app.marketplace.trips.TripSales;
import io.swagger.v3.oas.annotations.media.Schema;
import java.math.BigDecimal;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Money that an admin sends back after a complaint about a trip that is over. */
@Service
@Transactional(propagation = Propagation.MANDATORY)
public class Complaints {

    @Schema(name = "ComplaintPayer", description = "COMPANY: the company of the van, or the owner of the shared car")
    public enum Payer { COMPANY, PLATFORM }

    @Schema(name = "ComplaintState", description = "Whether money can go back. PAID_IN_CASH: the driver has it, so it cannot be sent from here")
    public enum State { POSSIBLE, TRIP_NOT_OVER, PAID_IN_CASH, REFUND_RUNNING, NOTHING_LEFT }

    /**
     * @param paid what was paid for the seats or the van
     * @param back what went back of it already
     */
    public record Possible(State state, BigDecimal paid, BigDecimal back) {

        public BigDecimal left() {
            return paid.subtract(back);
        }
    }

    private record Booking(UUID passengerId, String reference, UUID tripId, UUID commissionRuleId, boolean cash, boolean over) {}

    private final JdbcClient jdbc;
    private final PaidMoney payments;
    private final Refunds refunds;
    private final TripSales trips;
    private final ApplicationEventPublisher events;

    Complaints(JdbcClient jdbc, PaidMoney payments, Refunds refunds, TripSales trips, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.payments = payments;
        this.refunds = refunds;
        this.trips = trips;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public Possible possible(UUID bookingId) {
        return possible(booking(bookingId), fareOf(bookingId));
    }

    @Transactional(readOnly = true)
    public BigDecimal amount(UUID refundId) {
        return jdbc.sql("SELECT amount FROM refunds WHERE id = ?").param(refundId).query(BigDecimal.class).single();
    }

    /** @return the refund, which goes out by itself */
    public UUID refund(UUID bookingId, BigDecimal amount, Payer payer) {
        var booking = booking(bookingId);
        // Two admins at the same moment wait for each other here.
        jdbc.sql("SELECT id FROM bookings WHERE id = ? FOR UPDATE").param(bookingId).query(UUID.class).single();
        var id = send(booking, fareOf(bookingId), bookingId, amount);
        events.publishEvent(new ComplaintRefunded(
                bookingId, booking.reference(), booking.passengerId(), trips.summaries(List.of(booking.tripId())).get(booking.tripId()), booking.commissionRuleId(), amount,
                payer == Payer.COMPANY));
        return id;
    }

    /** The same for seats in a shared car. */
    @Transactional(readOnly = true)
    public Possible possibleOfCar(UUID csBookingId) {
        return possible(carBooking(csBookingId), payments.fareOfCar(csBookingId, false).orElse(null));
    }

    public UUID refundOfCar(UUID csBookingId, BigDecimal amount, Payer payer) {
        var id = send(carBooking(csBookingId), payments.fareOfCar(csBookingId, true).orElse(null), null, amount);
        events.publishEvent(new CarComplaintRefunded(csBookingId, id, amount, payer == Payer.COMPANY));
        return id;
    }

    /** One refund has one payment behind it, so the one with most money left. Nothing when the money pays for another booking now, or waits with a held ticket. */
    private PaidMoney.Fare fareOf(UUID bookingId) {
        var gone = jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM booking_changes WHERE from_booking_id = :id AND status = 'DONE')
                  OR EXISTS (SELECT 1 FROM ticket_holds WHERE booking_id = :id AND status = 'HELD')
                """).param("id", bookingId).query(Boolean.class).single();
        return gone ? null : refunds.sources(bookingId).stream().max(Comparator.comparing(Refunds.Source::left))
                .map(source -> new PaidMoney.Fare(source.id(), source.amount(), source.goingBack())).orElse(null);
    }

    private UUID send(Booking booking, PaidMoney.Fare paid, UUID bookingId, BigDecimal amount) {
        var possible = possible(booking, paid);
        if (possible.state() != State.POSSIBLE) {
            throw new ApiException(HttpStatus.CONFLICT, "COMPLAINT_" + possible.state(), "No money can be sent back for this booking now.");
        }
        if (amount.compareTo(possible.left()) > 0) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "COMPLAINT_TOO_MUCH", "This is more than the passenger paid.");
        }
        return refunds.decided(paid.id(), bookingId, amount, Reason.COMPLAINT);
    }

    private Possible possible(Booking booking, PaidMoney.Fare paid) {
        if (booking.cash()) {
            return new Possible(State.PAID_IN_CASH, BigDecimal.ZERO, BigDecimal.ZERO);
        }
        if (paid == null) {
            return new Possible(State.NOTHING_LEFT, BigDecimal.ZERO, BigDecimal.ZERO);
        }
        // One that failed is sent again, so it counts too.
        var back = jdbc.sql("SELECT coalesce(sum(amount), 0) FROM refunds WHERE payment_id = ? AND status <> 'REJECTED'").param(paid.id()).query(BigDecimal.class).single();
        var state = !booking.over() ? State.TRIP_NOT_OVER
                : paid.amount().compareTo(back) <= 0 ? State.NOTHING_LEFT
                : paid.goingBack() ? State.REFUND_RUNNING : State.POSSIBLE;
        return new Possible(state, paid.amount(), back);
    }

    private Booking booking(UUID id) {
        return jdbc.sql("""
                SELECT b.passenger_id, b.reference, b.trip_id, b.commission_rule_id, b.payment_method = 'CASH' AS cash,
                  b.status = 'CANCELLED' OR (b.status IN ('COMPLETED','NO_SHOW') AND t.actual_completed_at IS NOT NULL) AS over
                FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = ?
                """).param(id).query(Booking.class).single();
    }

    private Booking carBooking(UUID id) {
        return jdbc.sql("""
                SELECT b.passenger_id, b.reference, b.trip_id, b.commission_rule_id, false AS cash,
                  b.status = 'CANCELLED' OR (b.status IN ('COMPLETED','NO_SHOW') AND t.completed_at IS NOT NULL) AS over
                FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id WHERE b.id = ?
                """).param(id).query(Booking.class).single();
    }
}
