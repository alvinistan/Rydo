package app.marketplace.identity;

import app.marketplace.common.error.ApiException;
import java.time.Duration;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Counts attempts in the database, so that the limits hold on every server and also without Redis. */
@Component
class RateLimiter {

    private final JdbcClient jdbc;

    RateLimiter(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Counts one attempt and refuses it when there were too many. Call it before the work starts. */
    @Transactional(noRollbackFor = ApiException.class)
    public void hit(String kind, String subject, int limit, Duration window) {
        var hits = jdbc.sql("""
                INSERT INTO rate_limits AS r (bucket, hits, resets_at) VALUES (:bucket, 1, now() + make_interval(secs => :seconds))
                ON CONFLICT (bucket) DO UPDATE SET
                  hits = CASE WHEN r.resets_at <= now() THEN 1 ELSE r.hits + 1 END,
                  resets_at = CASE WHEN r.resets_at <= now() THEN EXCLUDED.resets_at ELSE r.resets_at END
                RETURNING hits
                """)
                .param("bucket", bucket(kind, subject)).param("seconds", window.toSeconds())
                .query(Integer.class).single();
        if (hits > limit) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS", "Too many attempts. Please wait and try again.");
        }
    }

    @Transactional
    public void reset(String kind, String subject) {
        jdbc.sql("DELETE FROM rate_limits WHERE bucket = ?").param(bucket(kind, subject)).update();
    }

    @Scheduled(fixedDelay = 3_600_000, initialDelay = 3_600_000)
    @Transactional
    public void removeOld() {
        jdbc.sql("DELETE FROM rate_limits WHERE resets_at < now()").update();
    }

    private static String bucket(String kind, String subject) {
        return kind + ":" + Hashes.sha256(subject);
    }
}
