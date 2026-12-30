package app.marketplace.common.idempotency;

import app.marketplace.common.error.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** A request that is sent twice with the same key does its work once. */
@Component
@Transactional(propagation = Propagation.MANDATORY)
public class Idempotency {

    private record Earlier(String requestHash, UUID id) {}

    private final JdbcClient jdbc;

    Idempotency(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** What the first request with this key made, or empty for a new one. A second request waits until the first has ended. */
    public Optional<UUID> earlier(UUID user, String operation, String key, Record input) {
        var hash = hash(input.toString());
        if (jdbc.sql("INSERT INTO idempotency_keys (user_id, operation, key, request_hash) VALUES (?, ?, ?, ?) ON CONFLICT DO NOTHING")
                .params(user, operation, key, hash).update() == 1) {
            return Optional.empty();
        }
        var earlier = jdbc.sql("""
                SELECT request_hash, (response_body->>'id')::uuid AS id FROM idempotency_keys WHERE user_id = ? AND operation = ? AND key = ?
                """).params(user, operation, key).query(Earlier.class).single();
        if (!earlier.requestHash().equals(hash)) {
            throw new ApiException(HttpStatus.CONFLICT, "KEY_REUSED", "This key was used for another booking.");
        }
        return Optional.of(earlier.id());
    }

    public void remember(UUID user, String operation, String key, UUID made) {
        jdbc.sql("""
                UPDATE idempotency_keys SET response_status = 201, response_body = jsonb_build_object('id', ?::text)
                WHERE user_id = ? AND operation = ? AND key = ?
                """).params(made.toString(), user, operation, key).update();
    }

    private static String hash(String text) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
