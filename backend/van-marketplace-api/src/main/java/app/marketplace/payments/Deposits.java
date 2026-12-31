package app.marketplace.payments;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.payments.DepositDto.Input;
import app.marketplace.payments.DepositDto.Reconciliation;
import app.marketplace.payments.DepositDto.View;
import app.marketplace.payments.DepositDto.Waiting;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Money that the payment company sent to the bank account of the platform. Companies are paid only from payments that have arrived. */
@Service
@Transactional
class Deposits {

    private record Paid(UUID id, String provider, BigDecimal amount, UUID depositId, String status) {}

    private static final List<String> ARRIVES = List.of("SUCCESS", "REFUND_PENDING", "PARTIALLY_REFUNDED", "REFUNDED");

    private static final String VIEW = """
            SELECT d.id, d.provider_reference AS reference, d.received_on, d.gross_amount AS payments_total, d.fee_amount AS fee, d.refund_amount AS refunds,
              d.net_amount AS arrived, (SELECT count(*) FROM payments WHERE gateway_deposit_id = d.id) AS payments, d.provider = 'sandbox' AS test
            FROM gateway_deposits d\s""";

    private final JdbcClient jdbc;
    private final Ledger ledger;
    private final AuditRecorder audit;
    private final BookingPayments payments;

    Deposits(JdbcClient jdbc, Ledger ledger, AuditRecorder audit, BookingPayments payments) {
        this.jdbc = jdbc;
        this.ledger = ledger;
        this.audit = audit;
        this.payments = payments;
    }

    @Transactional(readOnly = true)
    Reconciliation list() {
        return new Reconciliation(
                payments.lateAfterDays(),
                jdbc.sql("""
                        SELECT p.id, p.provider_reference AS reference, coalesce(b.reference, c.reference) AS booking, p.amount, p.created_at AS paid_at,
                          p.status <> 'SUCCESS' AS refunded, p.provider = 'sandbox' AS test, p.created_at < now() - make_interval(days => :days) AS late
                        FROM payments p LEFT JOIN bookings b ON b.id = p.booking_id LEFT JOIN cs_bookings c ON c.id = p.cs_booking_id
                        WHERE p.gateway_deposit_id IS NULL AND p.status IN (:arrives) ORDER BY p.created_at LIMIT 1000
                        """).param("arrives", ARRIVES).param("days", payments.lateAfterDays()).query(Waiting.class).list(),
                jdbc.sql(VIEW + "ORDER BY d.received_on DESC, d.created_at DESC LIMIT 100").query(View.class).list());
    }

    /** The three amounts must add up to what arrived, so that a typing mistake or a missing payment is found here and not later. */
    View add(Input input) {
        var ids = new TreeSet<>(input.paymentIds());
        var paid = jdbc.sql("SELECT id, provider, amount, gateway_deposit_id AS deposit_id, status FROM payments WHERE id IN (:ids) ORDER BY id FOR UPDATE")
                .param("ids", ids).query(Paid.class).list();
        if (paid.size() != ids.size() || paid.stream().map(Paid::provider).distinct().count() != 1
                || paid.stream().anyMatch(one -> one.depositId() != null || !ARRIVES.contains(one.status()))) {
            throw new ApiException(HttpStatus.CONFLICT, "DEPOSIT_PAYMENTS_CHANGED", "Some of these payments cannot be chosen any more. Load the page again.");
        }
        var gross = paid.stream().map(Paid::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
        if (gross.subtract(input.fee()).subtract(input.refunds()).compareTo(input.arrived()) != 0) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DEPOSIT_DOES_NOT_ADD_UP", "The payments less the fee and the refunds are not what arrived.");
        }
        var provider = paid.getFirst().provider();
        var id = jdbc.sql("""
                INSERT INTO gateway_deposits (provider, provider_reference, gross_amount, fee_amount, refund_amount, net_amount, received_on)
                VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (provider, provider_reference) DO NOTHING RETURNING id
                """).params(provider, input.reference().strip(), gross, input.fee(), input.refunds(), input.arrived(), input.receivedOn()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "DEPOSIT_KNOWN", "A deposit with this number is recorded already."));
        var left = input.fee();
        for (var i = 0; i < paid.size(); i++) {
            var fee = i == paid.size() - 1 ? left : input.fee().multiply(paid.get(i).amount()).divide(gross, 2, RoundingMode.DOWN);
            left = left.subtract(fee);
            jdbc.sql("UPDATE payments SET gateway_deposit_id = ?, gateway_fee = ? WHERE id = ?").params(id, fee, paid.get(i).id()).update();
        }
        ledger.postBank("Deposit of the payment company", List.of(
                new Ledger.Entry(Ledger.Account.BANK, null, input.arrived()), new Ledger.Entry(Ledger.Account.GATEWAY_FEES, null, input.fee()),
                new Ledger.Entry(Ledger.Account.PROVIDER_CLEARING, null, input.refunds().subtract(gross))));
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "DEPOSIT_RECORDED", "GATEWAY_DEPOSIT", id, null,
                Map.of("arrived", input.arrived(), "fee", input.fee(), "payments", paid.size())));
        return jdbc.sql(VIEW + "WHERE d.id = ?").param(id).query(View.class).single();
    }
}
