package app.marketplace.refunds;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.Bookings;
import app.marketplace.bookings.HoldEnded;
import app.marketplace.bookings.PriceDifference;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.payments.Ledger;
import app.marketplace.payments.MoneyToReturn;
import app.marketplace.payments.PaidMoney;
import app.marketplace.refunds.RefundDto.AdminView;
import app.marketplace.refunds.RefundDto.Reason;
import app.marketplace.refunds.RefundDto.Status;
import app.marketplace.refunds.RefundDto.View;
import java.math.BigDecimal;
import java.sql.Types;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Sends money back. A refund that follows from the terms of a booking is approved at once. The provider is asked afterwards, outside of
 * the transaction that ends the booking, so a slow or failing provider never blocks a cancellation.
 */
@Service
@Transactional
class Refunds {

    private static final Logger log = LoggerFactory.getLogger(Refunds.class);

    private record Row(UUID id, UUID paymentId, BigDecimal amount, Status status) {}

    private record Full(
            UUID id, String booking, String passenger, BigDecimal amount, BigDecimal paid, Reason reason, Status status, boolean extraCharge, Instant createdAt,
            Instant sentAt, Instant finishedAt, String providerReference, boolean test) {}

    private static final String ROW = """
            SELECT r.id, r.payment_id, r.amount, r.status FROM refunds r\s""";

    private static final String FULL = """
            SELECT r.id, coalesce(b.reference, c.reference) AS booking,
                   coalesce((SELECT x.full_name FROM booking_passengers x WHERE x.booking_id = b.id ORDER BY x.id LIMIT 1),
                            (SELECT x.full_name FROM cs_booking_passengers x WHERE x.booking_id = c.id ORDER BY x.seat_no LIMIT 1), '') AS passenger,
                   r.amount,
                   CASE WHEN r.booking_id IS NOT NULL AND p.additional_charge_id IS NULL THEN b.fare_amount ELSE p.amount END AS paid, r.reason, r.status, p.additional_charge_id IS NOT NULL AS extra_charge, r.created_at, r.sent_at, r.finished_at,
                   r.provider_reference, p.provider = 'sandbox' AS test
            FROM refunds r JOIN payments p ON p.id = r.payment_id
              LEFT JOIN bookings b ON b.id = coalesce(r.booking_id, p.booking_id) LEFT JOIN cs_bookings c ON c.id = p.cs_booking_id\s""";

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final PaidMoney payments;
    private final Ledger ledger;
    private final StatusHistory history;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;

    Refunds(
            JdbcClient jdbc, Bookings bookings, PaidMoney payments, Ledger ledger, StatusHistory history, AuditRecorder audit,
            ApplicationEventPublisher events, PlatformTransactionManager transactions) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.payments = payments;
        this.ledger = ledger;
        this.history = history;
        this.audit = audit;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
    }

    // ---- where refunds come from

    /** Extra charges come back in full, because the trip did not take place. */
    @EventListener
    void on(BookingCancelled event) {
        if (!event.ends()) {
            return;
        }
        var reason = Reason.valueOf(event.reason().name());
        payments.of(event.bookingId()).stream().filter(paid -> paid.chargeId() != null).forEach(paid -> {
            payments.willGoBack(paid.id(), reason.name());
            create(paid.id(), event.bookingId(), paid.amount(), reason, Status.APPROVED);
        });
        takeFrom(event.bookingId(), event.refund(), reason);
    }

    @EventListener
    void on(PriceDifference event) {
        takeFrom(event.bookingId(), event.amount(), Reason.PRICE_DIFFERENCE);
    }

    @EventListener
    void on(HoldEnded event) {
        if (event.refunded()) {
            takeFrom(event.bookingId(), event.back(), Reason.TOKEN_REFUNDED);
        }
    }

    /** What was paid for the seats or the van, now or for an earlier booking that this one took the place of. */
    record Source(UUID id, BigDecimal amount, BigDecimal left, boolean goingBack) {}

    /** The newest first. Money that arrived by mistake goes back in another way, so it is not here. */
    @Transactional(readOnly = true)
    List<Source> sources(UUID bookingId) {
        return jdbc.sql("""
                SELECT p.id, p.amount, p.amount - coalesce((SELECT sum(r.amount) FROM refunds r WHERE r.payment_id = p.id AND r.status <> 'REJECTED'), 0) AS left,
                  p.status = 'REFUND_PENDING' AS going_back
                FROM payments p WHERE p.booking_id IN (SELECT booking_sources(?)) AND p.additional_charge_id IS NULL
                  AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')
                  AND NOT EXISTS (SELECT 1 FROM refunds r WHERE r.payment_id = p.id AND r.reason IN ('PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT'))
                ORDER BY p.created_at DESC, p.id
                """).param(bookingId).query(Source.class).list();
    }

    private void takeFrom(UUID bookingId, BigDecimal amount, Reason reason) {
        var open = amount;
        for (var source : sources(bookingId)) {
            var part = open.min(source.left());
            if (part.signum() > 0) {
                payments.willGoBack(source.id(), reason.name());
                create(source.id(), bookingId, part, reason, Status.APPROVED);
                open = open.subtract(part);
            }
        }
        if (open.signum() > 0) {
            throw new IllegalStateException("Booking " + bookingId + " gives back more than was paid for it");
        }
    }

    /** A wrong amount needs a person to look at it. */
    @EventListener
    void on(MoneyToReturn event) {
        create(event.paymentId(), null, event.amount(), Reason.valueOf(event.reason().name()),
                event.reason() == MoneyToReturn.Reason.WRONG_AMOUNT ? Status.REQUESTED : Status.APPROVED);
    }

    /** The terms of a booking of Car Sharing decide the amount, so nobody has to approve it. */
    @Transactional(propagation = Propagation.MANDATORY)
    UUID ofCar(UUID csBookingId, BigDecimal amount, Reason reason) {
        var paid = payments.ofCar(csBookingId);
        payments.willGoBack(paid.id(), reason.name());
        return create(paid.id(), null, amount, reason, Status.APPROVED);
    }

    /** An admin decided it, so nobody else has to approve it. */
    @Transactional(propagation = Propagation.MANDATORY)
    UUID decided(UUID payment, UUID bookingId, BigDecimal amount, Reason reason) {
        payments.willGoBack(payment, reason.name());
        var id = create(payment, bookingId, amount, reason, Status.APPROVED);
        jdbc.sql("UPDATE refunds SET approved_by = ? WHERE id = ?").params(CurrentUser.id(), id).update();
        return id;
    }

    /** @param booking of a van that the money comes back from. Null when it is the one of the payment, or a shared car */
    private UUID create(UUID payment, UUID booking, BigDecimal amount, Reason reason, Status status) {
        var id = jdbc.sql("INSERT INTO refunds (payment_id, booking_id, amount, reason, status) VALUES (:payment, :booking, :amount, :reason, :status) RETURNING id")
                .param("payment", payment).param("booking", booking, Types.OTHER).param("amount", amount).param("reason", reason.name()).param("status", status.name())
                .query(UUID.class).single();
        history.record(StatusHistory.Kind.REFUND, id, null, status.name(), null, reason.name());
        ledger.postPayment(payment, "Refund " + reason, List.of(
                new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, amount), new Ledger.Entry(Ledger.Account.PASSENGER_REFUNDS, null, amount.negate())));
        return id;
    }

    // ---- sending

    /** One after the other. Each is marked as sent before the provider is asked, so that two servers never send the same one. */
    @Scheduled(fixedDelay = 30_000, initialDelay = 30_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void send() {
        for (var id : jdbc.sql("SELECT id FROM refunds WHERE status = 'APPROVED' ORDER BY created_at LIMIT 200").query(UUID.class).list()) {
            var row = transaction.execute(state -> {
                var found = lock(id);
                if (found.status() != Status.APPROVED) {
                    return null;
                }
                set(found, Status.SENT, null, null);
                return found;
            });
            if (row == null) {
                continue;
            }
            boolean back;
            try {
                back = payments.send(row.paymentId(), id, row.amount());
            } catch (RuntimeException e) {
                log.error("Refund {} was not accepted by the provider", id, e);
                transaction.executeWithoutResult(state -> set(lock(id), Status.FAILED, null, "The provider did not accept it"));
                continue;
            }
            if (back) {
                transaction.executeWithoutResult(state -> finish(lock(id), null, null));
            }
        }
    }

    private void finish(Row row, UUID actor, String reference) {
        if (reference != null) {
            jdbc.sql("UPDATE refunds SET provider_reference = ? WHERE id = ?").params(reference, row.id()).update();
        }
        set(row, Status.SUCCEEDED, actor, null);
        // One payment can have several refunds. It is done when the last one has arrived.
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM refunds WHERE payment_id = ? AND status NOT IN ('SUCCEEDED','REJECTED'))").param(row.paymentId()).query(Boolean.class).single()) {
            payments.isBack(row.paymentId(), jdbc.sql("SELECT sum(amount) FROM refunds WHERE payment_id = ? AND status = 'SUCCEEDED'").param(row.paymentId())
                    .query(BigDecimal.class).single());
        }
        ledger.postPayment(row.paymentId(), "Refund has arrived", List.of(
                new Ledger.Entry(Ledger.Account.PASSENGER_REFUNDS, null, row.amount()), new Ledger.Entry(Ledger.Account.PROVIDER_CLEARING, null, row.amount().negate())));
        events.publishEvent(jdbc.sql("""
                SELECT coalesce(b.passenger_id, c.passenger_id) AS passenger_user_id, b.id AS booking_id, coalesce(b.reference, c.reference) AS reference, r.amount
                FROM refunds r JOIN payments p ON p.id = r.payment_id LEFT JOIN bookings b ON b.id = coalesce(r.booking_id, p.booking_id) LEFT JOIN cs_bookings c ON c.id = p.cs_booking_id
                WHERE r.id = ?
                """).param(row.id()).query(RefundPaid.class).single());
    }

    // ---- for admins

    @Transactional(readOnly = true)
    List<AdminView> list() {
        return jdbc.sql(FULL + """
                ORDER BY array_position(ARRAY['REQUESTED','FAILED','SENT','APPROVED'], r.status) NULLS LAST, r.created_at DESC LIMIT 300
                """).query(Full.class).list().stream().map(Refunds::adminView).toList();
    }

    @Transactional(readOnly = true)
    List<AdminView> ofReference(String reference) {
        return jdbc.sql(FULL + "WHERE coalesce(b.reference, c.reference) = ? ORDER BY r.created_at, r.id").param(reference).query(Full.class).list().stream()
                .map(Refunds::adminView).toList();
    }

    AdminView approve(UUID id) {
        var row = lock(id);
        if (row.status() == Status.SENT) {
            // Nothing was heard of it. The provider knows the number of the refund, so asking again never pays twice.
            set(row, Status.FAILED, CurrentUser.id(), "Asked again");
            row = lock(id);
        }
        if (row.status() != Status.REQUESTED && row.status() != Status.FAILED) {
            throw wrongStatus();
        }
        jdbc.sql("UPDATE refunds SET approved_by = ? WHERE id = ?").params(CurrentUser.id(), id).update();
        set(row, Status.APPROVED, CurrentUser.id(), null);
        record(row, "REFUND_APPROVED", Status.APPROVED);
        return one(id);
    }

    AdminView arrived(UUID id, String reference) {
        var row = lock(id);
        if (row.status() != Status.SENT) {
            throw wrongStatus();
        }
        finish(row, CurrentUser.id(), reference.strip());
        record(row, "REFUND_CONFIRMED", Status.SUCCEEDED);
        return one(id);
    }

    private void record(Row row, String action, Status to) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "REFUND", row.id(), Map.of("status", row.status().name()),
                Map.of("status", to.name(), "amount", row.amount())));
    }

    // ---- for the passenger

    @Transactional(readOnly = true)
    List<View> ofBooking(UUID bookingId) {
        if (!bookings.isOwn(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
        return views("coalesce(r.booking_id, p.booking_id)", bookingId);
    }

    @Transactional(readOnly = true)
    List<View> ofCarBooking(UUID id) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM cs_bookings WHERE id = ? AND passenger_id = ?)").params(id, CurrentUser.id()).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
        return views("p.cs_booking_id", id);
    }

    private List<View> views(String column, UUID bookingId) {
        return jdbc.sql(FULL + "WHERE " + column + " = ? ORDER BY r.created_at, r.id").param(bookingId).query(Full.class).list().stream().map(row -> new View(
                row.id(), row.amount(), row.paid(), row.reason(), row.status(), row.extraCharge(), row.createdAt(), row.sentAt(), row.finishedAt(), row.test())).toList();
    }

    // ----

    private AdminView one(UUID id) {
        return adminView(jdbc.sql(FULL + "WHERE r.id = ?").param(id).query(Full.class).single());
    }

    private static AdminView adminView(Full row) {
        return new AdminView(
                row.id(), row.booking(), row.passenger(), row.amount(), row.paid(), row.reason(), row.status(), row.createdAt(), row.sentAt(), row.finishedAt(),
                row.providerReference(), row.test());
    }

    private Row lock(UUID id) {
        return jdbc.sql(ROW + "WHERE r.id = ? FOR UPDATE OF r").param(id).query(Row.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "REFUND_NOT_FOUND", "There is no such refund."));
    }

    private void set(Row row, Status to, UUID actor, String reason) {
        jdbc.sql("""
                UPDATE refunds SET status = :to, updated_at = now(), sent_at = CASE WHEN :to = 'SENT' THEN now() ELSE sent_at END,
                  finished_at = CASE WHEN :to = 'SUCCEEDED' THEN now() END WHERE id = :id
                """).param("to", to.name()).param("id", row.id()).update();
        history.record(StatusHistory.Kind.REFUND, row.id(), row.status().name(), to.name(), actor, reason);
    }

    private static ApiException wrongStatus() {
        return new ApiException(HttpStatus.CONFLICT, "REFUND_STATUS_WRONG", "This refund is at another step already.");
    }
}
