package app.marketplace.payments;

import java.math.BigDecimal;
import java.sql.Types;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Every movement of money, written on two sides. The database refuses one that does not add up to zero, and never changes a row. */
@Service
public class Ledger {

    public enum Account {
        PROVIDER_CLEARING, CUSTOMER_PREPAYMENT, OWNER_PAYABLE, PLATFORM_COMMISSION, PLATFORM_DIFFERENCE, DIFFERENCE_HELD, PASSENGER_REFUNDS,
        GATEWAY_FEES, BANK, SERVICE_FEES, COMPLAINT_COSTS
    }

    /** @param amount what the platform has or is owed is positive, what it owes or has earned is negative */
    public record Entry(Account account, UUID ownerId, BigDecimal amount) {}

    private final JdbcClient jdbc;

    Ledger(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Something that happened to a booking of Seat Reservation or Full Van Hire. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void post(UUID bookingId, String description, List<Entry> entries) {
        write(bookingId, null, description, entries);
    }

    /** Something that happened to a booking of Car Sharing. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void postCar(UUID csBookingId, String description, List<Entry> entries) {
        write(null, csBookingId, description, entries);
    }

    /** Money that came or went with a payment, of whichever service it is. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void postPayment(UUID paymentId, String description, List<Entry> entries) {
        record Of(UUID bookingId, UUID csBookingId) {}
        var of = jdbc.sql("SELECT booking_id, cs_booking_id FROM payments WHERE id = ?").param(paymentId).query(Of.class).single();
        write(of.bookingId(), of.csBookingId(), description, entries);
    }

    /** Money that belongs to many bookings at once: a deposit of the payment company or a transfer to a company. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void postBank(String description, List<Entry> entries) {
        write(null, null, description, entries);
    }

    private void write(UUID bookingId, UUID csBookingId, String description, List<Entry> entries) {
        var id = UUID.randomUUID();
        for (var entry : entries) {
            if (entry.amount().signum() != 0) {
                jdbc.sql("""
                        INSERT INTO ledger_entries (transaction_id, account, owner_id, booking_id, cs_booking_id, amount, description)
                        VALUES (:id, :account, :owner, :booking, :car, :amount, :text)
                        """)
                        .param("id", id).param("account", entry.account().name()).param("owner", entry.ownerId(), Types.OTHER).param("booking", bookingId, Types.OTHER)
                        .param("car", csBookingId, Types.OTHER)
                        .param("amount", entry.amount()).param("text", description).update();
            }
        }
    }
}
