package app.marketplace.payments;

import app.marketplace.common.audit.StatusHistory;
import app.marketplace.payments.PaymentDto.Status;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Money that passengers have paid, for sending it back. */
@Service
@Transactional(propagation = Propagation.MANDATORY)
public class PaidMoney {

    /** @param chargeId set when this paid an extra charge and not the fare */
    public record Paid(UUID id, UUID chargeId, BigDecimal amount) {}

    private final JdbcClient jdbc;
    private final StatusHistory history;
    private final Optional<PaymentProvider> provider;

    PaidMoney(JdbcClient jdbc, StatusHistory history, Optional<PaymentProvider> provider) {
        this.jdbc = jdbc;
        this.history = history;
        this.provider = provider;
    }

    /** Everything that counts as paid for a booking. */
    public List<Paid> of(UUID bookingId) {
        return jdbc.sql("SELECT id, additional_charge_id AS charge_id, amount FROM payments WHERE booking_id = ? AND status = 'SUCCESS' ORDER BY created_at FOR UPDATE")
                .param(bookingId).query(Paid.class).list();
    }

    /** @param goingBack while a part of it is on its way back */
    public record Fare(UUID id, BigDecimal amount, boolean goingBack) {}

    /** What was paid for the seats or the van, also when a part of it went back. A second payment by mistake does not count. */
    public Optional<Fare> fareOf(UUID bookingId, boolean forChange) {
        return fare("booking_id", bookingId, forChange);
    }

    /** The same for a shared car, with the service fee in it. */
    public Optional<Fare> fareOfCar(UUID csBookingId, boolean forChange) {
        return fare("cs_booking_id", csBookingId, forChange);
    }

    private Optional<Fare> fare(String column, UUID bookingId, boolean forChange) {
        return jdbc.sql("SELECT id, amount, status = 'REFUND_PENDING' AS going_back FROM payments WHERE " + column + """
                 = ? AND additional_charge_id IS NULL
                  AND status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')
                ORDER BY array_position(ARRAY['SUCCESS','PARTIALLY_REFUNDED','REFUND_PENDING','REFUNDED'], status), created_at LIMIT 1""" + (forChange ? " FOR UPDATE" : ""))
                .param(bookingId).query(Fare.class).optional();
    }

    /** What was paid for seats in a shared car. A confirmed booking has exactly one such payment. */
    public Paid ofCar(UUID csBookingId) {
        return jdbc.sql("SELECT id, NULL::uuid AS charge_id, amount FROM payments WHERE cs_booking_id = ? AND status = 'SUCCESS' FOR UPDATE").param(csBookingId)
                .query(Paid.class).single();
    }

    public void willGoBack(UUID paymentId, String reason) {
        set(paymentId, Status.REFUND_PENDING, reason);
    }

    /** @param total everything of this payment that is back with the passenger */
    public void isBack(UUID paymentId, BigDecimal total) {
        var amount = jdbc.sql("SELECT amount FROM payments WHERE id = ?").param(paymentId).query(BigDecimal.class).single();
        set(paymentId, total.compareTo(amount) < 0 ? Status.PARTIALLY_REFUNDED : Status.REFUNDED, null);
    }

    /**
     * Asks the provider to send the money back. Called outside of a transaction, because the provider may take long to answer.
     *
     * @return true if the money is back already
     */
    @Transactional(propagation = Propagation.NEVER)
    public boolean send(UUID paymentId, UUID refundId, BigDecimal amount) {
        record Sent(String provider, String providerReference) {}
        var payment = jdbc.sql("SELECT provider, provider_reference FROM payments WHERE id = ?").param(paymentId).query(Sent.class).single();
        return provider.filter(known -> known.name().equals(payment.provider()))
                .orElseThrow(() -> new IllegalStateException("The provider " + payment.provider() + " is not connected"))
                .giveBack(refundId, payment.providerReference(), amount) == PaymentProvider.Return.DONE;
    }

    private void set(UUID id, Status to, String reason) {
        var from = jdbc.sql("SELECT status FROM payments WHERE id = ? FOR UPDATE").param(id).query(String.class).single();
        if (!from.equals(to.name())) {
            jdbc.sql("UPDATE payments SET status = ?, updated_at = now() WHERE id = ?").params(to.name(), id).update();
            history.record(StatusHistory.Kind.PAYMENT, id, from, to.name(), null, reason);
        }
    }
}
