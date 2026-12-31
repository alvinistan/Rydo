package app.marketplace.settlements;

import app.marketplace.common.Checks.Waiting;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Payouts that do not go on by themselves: an admin must approve them, the bank sent them back, or there is no approved account. */
@Service
public class PayoutsStuck {

    private final JdbcClient jdbc;

    PayoutsStuck(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Waiting waiting() {
        return jdbc.sql("""
                SELECT count(*) AS count, min(s.created_at) AS oldest FROM settlements s WHERE s.status = 'DRAFT'
                  OR s.status = 'APPROVED' AND NOT EXISTS (SELECT 1 FROM payouts p WHERE p.settlement_id = s.id AND p.status <> 'RETURNED')
                """).query(Waiting.class).single();
    }
}
