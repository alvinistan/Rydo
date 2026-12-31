package app.marketplace.refunds;

import app.marketplace.common.Checks.Waiting;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Refunds that go on only after an admin has looked at them. */
@Service
public class RefundsToApprove {

    private final JdbcClient jdbc;

    RefundsToApprove(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Waiting waiting() {
        return jdbc.sql("SELECT count(*) AS count, min(created_at) AS oldest FROM refunds WHERE status IN ('REQUESTED', 'FAILED')").query(Waiting.class).single();
    }
}
