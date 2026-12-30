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
        PROVIDER_CLEARING, CUSTOMER_PREPAYMENT, OWNER_PAYABLE, PLATFORM_COMMISSION, PLATFORM_DIFFERENCE, DIFFERENCE_HELD, PASSENGER_REFUNDS
    }

    /** @param amount what the platform has or is owed is positive, what it owes or has earned is negative */
    public record Entry(Account account, UUID ownerId, BigDecimal amount) {}

    private final JdbcClient jdbc;

    Ledger(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void post(UUID bookingId, String description, List<Entry> entries) {
        var id = UUID.randomUUID();
        for (var entry : entries) {
            if (entry.amount().signum() != 0) {
                jdbc.sql("INSERT INTO ledger_entries (transaction_id, account, owner_id, booking_id, amount, description) VALUES (:id, :account, :owner, :booking, :amount, :text)")
                        .param("id", id).param("account", entry.account().name()).param("owner", entry.ownerId(), Types.OTHER).param("booking", bookingId)
                        .param("amount", entry.amount()).param("text", description).update();
            }
        }
    }
}
