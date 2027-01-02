package app.marketplace.payments;

import app.marketplace.common.Checks.Waiting;
import app.marketplace.payments.PaymentDto.OfBooking;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What an admin sees of payments: those of one booking, and those that should have reached the bank by now. */
@Service
@Transactional(readOnly = true)
public class BookingPayments {

    private static final String LATE = """
            FROM payments p WHERE p.gateway_deposit_id IS NULL AND p.status IN ('SUCCESS', 'REFUND_PENDING', 'PARTIALLY_REFUNDED', 'REFUNDED')
              AND p.created_at < now() - make_interval(days => ?)""";

    private final JdbcClient jdbc;
    private final int lateAfterDays;

    BookingPayments(JdbcClient jdbc, @Value("${DEPOSIT_LATE_DAYS:7}") int lateAfterDays) {
        this.jdbc = jdbc;
        this.lateAfterDays = lateAfterDays;
    }

    /** Payments that the payment company has not sent to the bank in the usual time. */
    public Waiting late() {
        return jdbc.sql("SELECT count(*) AS count, min(p.created_at) AS oldest " + LATE).param(lateAfterDays).query(Waiting.class).single();
    }

    int lateAfterDays() {
        return lateAfterDays;
    }

    /** With the payments of the earlier bookings that this one took the place of. Empty also for a booking that is paid in cash, or that does not exist. */
    List<OfBooking> of(String reference) {
        return jdbc.sql("""
                SELECT p.id, p.provider_reference AS reference, p.amount, p.status, p.created_at, p.additional_charge_id IS NOT NULL AS extra_charge, p.gateway_fee AS fee,
                  d.provider_reference AS deposit_reference, d.received_on AS deposited_on, p.provider = 'sandbox' AS test
                FROM payments p LEFT JOIN bookings b ON b.id = p.booking_id LEFT JOIN cs_bookings c ON c.id = p.cs_booking_id
                  LEFT JOIN gateway_deposits d ON d.id = p.gateway_deposit_id
                WHERE p.booking_id IN (SELECT booking_sources(x.id) FROM bookings x WHERE x.reference = upper(:reference)) OR c.reference = upper(:reference)
                ORDER BY p.created_at, p.id
                """).param("reference", reference.strip()).query(OfBooking.class).list();
    }
}
