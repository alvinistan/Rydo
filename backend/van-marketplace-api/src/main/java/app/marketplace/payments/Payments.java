package app.marketplace.payments;

import app.marketplace.bookings.Bookings;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.payments.PaymentDto.Input;
import app.marketplace.payments.PaymentDto.Service;
import app.marketplace.payments.PaymentDto.Status;
import app.marketplace.payments.PaymentDto.View;
import app.marketplace.privatehire.Charges;
import java.math.BigDecimal;
import java.sql.Types;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.annotation.Transactional;

/** Online payments of bookings and of their extra charges. Only a signed message of the provider says that money has arrived. */
@org.springframework.stereotype.Service
@Transactional
class Payments {

    private static final Logger log = LoggerFactory.getLogger(Payments.class);

    private record Row(UUID id, UUID bookingId, UUID csBookingId, UUID additionalChargeId, BigDecimal amount, Status status) {

        Service service() {
            return csBookingId == null ? Service.VAN : Service.CAR_SHARING;
        }

        UUID anyBookingId() {
            return csBookingId == null ? bookingId : csBookingId;
        }
    }

    private static final String SELECT = "SELECT id, booking_id, cs_booking_id, additional_charge_id, amount, status FROM payments ";

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final Charges charges;
    private final CarBookingPayments carBookings;
    private final StatusHistory history;
    private final Ledger ledger;
    private final ApplicationEventPublisher events;
    private final Optional<PaymentProvider> provider;

    Payments(
            JdbcClient jdbc, Bookings bookings, Charges charges, CarBookingPayments carBookings, StatusHistory history, Ledger ledger,
            ApplicationEventPublisher events, Optional<PaymentProvider> provider,
            @Value("${marketplace.payments.provider}") String configured) {
        if (provider.isEmpty() && !configured.equals("none")) {
            throw new IllegalStateException("Unknown PAYMENT_PROVIDER: " + configured);
        }
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.charges = charges;
        this.carBookings = carBookings;
        this.history = history;
        this.ledger = ledger;
        this.events = events;
        this.provider = provider;
    }

    /** Asking twice gives the same payment, as long as it has not failed. */
    View initialize(Input in) {
        var with = provider();
        var car = in.service() == Service.CAR_SHARING;
        if (car && in.chargeId() != null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "CHARGE_NOT_POSSIBLE", "Car Sharing has no extra charges.");
        }
        var chargeId = in.chargeId();
        var amount = car ? carBookings.due(in.bookingId())
                : chargeId == null ? bookings.due(in.bookingId(), in.transferNotice()).amount() : charges.due(in.bookingId(), chargeId);
        var column = car ? "cs_booking_id" : "booking_id";
        var open = jdbc.sql(SELECT + "WHERE " + column + " = :booking AND additional_charge_id IS NOT DISTINCT FROM :charge AND provider = :provider "
                + "AND status IN ('INITIATED','PENDING')")
                .param("booking", in.bookingId()).param("charge", chargeId, Types.OTHER).param("provider", with.name()).query(Row.class).optional();
        var id = open.map(Row::id).orElseGet(() -> {
            var made = jdbc.sql("INSERT INTO payments (" + column + ", additional_charge_id, provider, amount) VALUES (:booking, :charge, :provider, :amount) RETURNING id")
                    .param("booking", in.bookingId()).param("charge", chargeId, Types.OTHER).param("provider", with.name()).param("amount", amount).query(UUID.class).single();
            history.record(StatusHistory.Kind.PAYMENT, made, null, Status.INITIATED.name(), CurrentUser.id(), null);
            return made;
        });
        var checkout = with.start(id, amount);
        jdbc.sql("UPDATE payments SET provider_reference = ?, updated_at = now() WHERE id = ?").params(checkout.reference(), id).update();
        return new View(id, in.bookingId(), chargeId, car ? Service.CAR_SHARING : Service.VAN, amount, Status.INITIATED, checkout.checkoutUrl(), isTest());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        var row = own(id);
        return new View(row.id(), row.anyBookingId(), row.additionalChargeId(), row.service(), row.amount(), row.status(), null, isTest());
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
                """).param("payment", row == null ? null : row.id(), Types.OTHER).param("provider", name).param("event", event.eventId())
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
            log.error("Payment {} has another amount than was asked for", row.id());
            var arrived = event.amount().min(row.amount());
            book(row, arrived);
            giveBack(row, arrived, MoneyToReturn.Reason.WRONG_AMOUNT);
            return;
        }
        book(row, row.amount());
        if (row.service() == Service.CAR_SHARING) {
            paidCar(row);
            return;
        }
        switch (row.additionalChargeId() == null ? bookings.confirm(row.bookingId()) : charges.confirm(row.additionalChargeId())) {
            case CONFIRMED -> set(row, Status.SUCCESS, null);
            case ALREADY_CONFIRMED -> giveBack(row, row.amount(), MoneyToReturn.Reason.PAID_TWICE);
            case NOT_POSSIBLE -> giveBack(row, row.amount(), MoneyToReturn.Reason.PAID_TOO_LATE);
        }
    }

    /** The database confirms a shared seat only when its payment is there, so the payment is marked first. */
    private void paidCar(Row row) {
        set(row, Status.SUCCESS, null);
        var paid = new Row(row.id(), null, row.csBookingId(), null, row.amount(), Status.SUCCESS);
        switch (carBookings.confirm(row.csBookingId())) {
            case CONFIRMED -> { }
            case ALREADY_CONFIRMED -> giveBack(paid, row.amount(), MoneyToReturn.Reason.PAID_TWICE);
            case NOT_POSSIBLE -> giveBack(paid, row.amount(), MoneyToReturn.Reason.PAID_TOO_LATE);
        }
    }

    private void book(Row row, BigDecimal arrived) {
        ledger.postPayment(row.id(), "Paid by the passenger", List.of(
                new Ledger.Entry(Ledger.Account.PROVIDER_CLEARING, null, arrived), new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, arrived.negate())));
    }

    private void giveBack(Row row, BigDecimal amount, MoneyToReturn.Reason reason) {
        set(row, Status.REFUND_PENDING, reason.name());
        events.publishEvent(new MoneyToReturn(row.id(), amount, reason));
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
        return jdbc.sql(SELECT + "WHERE id = ?").param(id).query(Row.class).optional()
                .filter(row -> row.csBookingId() == null ? bookings.isOwn(row.bookingId()) : carBookings.isOwn(row.csBookingId()))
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
