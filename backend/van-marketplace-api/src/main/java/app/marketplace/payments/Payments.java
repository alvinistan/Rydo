package app.marketplace.payments;

import app.marketplace.bookings.Bookings;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.payments.PaymentDto.Status;
import app.marketplace.payments.PaymentDto.View;
import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Online payments of bookings. Only a signed message of the provider says that money has arrived. */
@Service
@Transactional
class Payments {

    private static final Logger log = LoggerFactory.getLogger(Payments.class);

    private record Row(UUID id, UUID bookingId, BigDecimal amount, Status status) {}

    private static final String SELECT = "SELECT id, booking_id, amount, status FROM payments ";

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final StatusHistory history;
    private final Optional<PaymentProvider> provider;

    Payments(
            JdbcClient jdbc, Bookings bookings, StatusHistory history, Optional<PaymentProvider> provider,
            @Value("${marketplace.payments.provider}") String configured) {
        if (provider.isEmpty() && !configured.equals("none")) {
            throw new IllegalStateException("Unknown PAYMENT_PROVIDER: " + configured);
        }
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.history = history;
        this.provider = provider;
    }

    /** Asking twice gives the same payment, as long as it has not failed. */
    View initialize(UUID bookingId, String transferNotice) {
        var with = provider();
        var due = bookings.due(bookingId, transferNotice);
        var open = jdbc.sql(SELECT + "WHERE booking_id = ? AND provider = ? AND status IN ('INITIATED','PENDING')").params(bookingId, with.name())
                .query(Row.class).optional();
        var id = open.map(Row::id).orElseGet(() -> {
            var made = jdbc.sql("INSERT INTO payments (booking_id, provider, amount) VALUES (?, ?, ?) RETURNING id")
                    .params(bookingId, with.name(), due.amount()).query(UUID.class).single();
            history.record(StatusHistory.Kind.PAYMENT, made, null, Status.INITIATED.name(), CurrentUser.id(), null);
            return made;
        });
        var checkout = with.start(id, due.amount());
        jdbc.sql("UPDATE payments SET provider_reference = ?, updated_at = now() WHERE id = ?").params(checkout.reference(), id).update();
        return new View(id, bookingId, due.amount(), Status.INITIATED, checkout.checkoutUrl(), isTest());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        var row = own(id);
        return new View(row.id(), row.bookingId(), row.amount(), row.status(), null, isTest());
    }

    /** The passenger plays the bank. Exists only with the sandbox. */
    View testResult(UUID id, boolean paid) {
        if (!(provider.orElse(null) instanceof SandboxProvider sandbox)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "There is no test payment here.");
        }
        var row = own(id);
        var message = sandbox.message(id, paid, row.amount());
        receive(sandbox.name(), message.body(), message.signature());
        return get(id);
    }

    void receive(String name, String body, String signature) {
        var from = provider.filter(known -> known.name().equals(name))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "There is no such payment provider."));
        var event = from.read(body, signature);
        var row = jdbc.sql(SELECT + "WHERE id = ? AND provider = ? FOR UPDATE").params(event.paymentId(), name).query(Row.class).optional().orElse(null);
        var isNew = jdbc.sql("""
                INSERT INTO payment_events (payment_id, provider, provider_event_id, event_type, payload)
                VALUES (:payment, :provider, :event, :type, :payload::jsonb) ON CONFLICT DO NOTHING
                """).param("payment", row == null ? null : row.id(), java.sql.Types.OTHER).param("provider", name).param("event", event.eventId())
                .param("type", event.paid() ? "PAID" : "FAILED").param("payload", body).update() == 1;
        if (row == null) {
            log.error("A message of {} is about an unknown payment: event {}", name, event.eventId());
            return;
        }
        if (!isNew) {
            return;
        }
        switch (row.status()) {
            case INITIATED, PENDING, FAILED, EXPIRED -> {
                if (event.paid()) {
                    paid(row, event);
                } else if (row.status() != Status.FAILED) {
                    set(row, Status.FAILED, null);
                }
            }
            // The money of this payment is already counted, so a second message changes nothing.
            default -> log.warn("A further message of {} for payment {} in state {}", name, row.id(), row.status());
        }
    }

    private void paid(Row row, PaymentProvider.Event event) {
        if (event.amount().compareTo(row.amount()) != 0 || !"LKR".equals(event.currency())) {
            log.error("Payment {} has another amount than the booking", row.id());
            set(row, Status.REFUND_PENDING, "Amount " + event.amount() + " " + event.currency() + " does not fit");
            return;
        }
        switch (bookings.confirm(row.bookingId())) {
            case CONFIRMED -> set(row, Status.SUCCESS, null);
            case ALREADY_CONFIRMED -> set(row, Status.REFUND_PENDING, "The booking was already paid");
            case NOT_POSSIBLE -> set(row, Status.REFUND_PENDING, "The money came too late");
        }
    }

    /** Payments that were left open. If the money comes after all, it is still handled. */
    @Scheduled(fixedDelay = 600_000, initialDelay = 120_000)
    public void expire() {
        jdbc.sql(SELECT + "WHERE status IN ('INITIATED','PENDING') AND created_at < now() - interval '1 hour' LIMIT 500 FOR UPDATE SKIP LOCKED")
                .query(Row.class).list().forEach(row -> set(row, Status.EXPIRED, null));
    }

    private void set(Row row, Status to, String reason) {
        jdbc.sql("UPDATE payments SET status = ?, updated_at = now() WHERE id = ?").params(to.name(), row.id()).update();
        history.record(StatusHistory.Kind.PAYMENT, row.id(), row.status().name(), to.name(), null, reason);
    }

    private Row own(UUID id) {
        return jdbc.sql(SELECT + "WHERE id = ?").param(id).query(Row.class).optional().filter(row -> bookings.isOwn(row.bookingId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PAYMENT_NOT_FOUND", "There is no such payment."));
    }

    private PaymentProvider provider() {
        return provider.orElseThrow(() -> new ApiException(
                HttpStatus.SERVICE_UNAVAILABLE, "PAYMENTS_NOT_AVAILABLE", "Online payment is not available yet."));
    }

    private boolean isTest() {
        return provider.orElse(null) instanceof SandboxProvider;
    }
}
