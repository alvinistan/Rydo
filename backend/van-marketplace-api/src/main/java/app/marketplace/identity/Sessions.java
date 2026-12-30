package app.marketplace.identity;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.AccessTokens;
import app.marketplace.users.Account;
import app.marketplace.users.Accounts;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Sessions are families of refresh tokens. Each use replaces the token, so a stolen copy is noticed. */
@Service
class Sessions {

    /** Two tabs, or a lost answer, may send the same token twice within a moment. That is not theft. */
    private static final Duration REPEAT_ALLOWED = Duration.ofSeconds(30);
    private static final Duration LIFETIME = Duration.ofDays(30);
    private static final Duration STAFF_LIFETIME = Duration.ofHours(12);
    private static final Set<String> STAFF = Set.of("ADMIN", "SUPPORT", "FINANCE");

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final AccessTokens accessTokens;
    private final AuditRecorder audit;
    private final SecureRandom random = new SecureRandom();

    Sessions(JdbcClient jdbc, Accounts accounts, AccessTokens accessTokens, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.accessTokens = accessTokens;
        this.audit = audit;
    }

    record Session(String accessToken, String refreshToken, Instant refreshExpiresAt) {}

    private record Stored(
            UUID id, UUID userId, UUID familyId, boolean secondFactor, Instant expiresAt, Instant rotatedAt, Instant revokedAt) {}

    /** A refusal must not undo what the caller saved, such as the used code. */
    @Transactional(noRollbackFor = ApiException.class)
    Session start(Account account, boolean secondFactor) {
        requireActive(account);
        return issue(account, UUID.randomUUID(), secondFactor, Instant.now().plus(secondFactor ? STAFF_LIFETIME : LIFETIME));
    }

    @Transactional(noRollbackFor = ApiException.class)
    Session refresh(String token) {
        var stored = jdbc.sql("""
                SELECT id, user_id, family_id, second_factor, expires_at, rotated_at, revoked_at
                FROM refresh_tokens WHERE token_hash = ? FOR UPDATE
                """)
                .param(Hashes.sha256(token))
                .query((row, n) -> new Stored(
                        row.getObject("id", UUID.class), row.getObject("user_id", UUID.class), row.getObject("family_id", UUID.class),
                        row.getBoolean("second_factor"), instant(row.getObject("expires_at", OffsetDateTime.class)),
                        instant(row.getObject("rotated_at", OffsetDateTime.class)), instant(row.getObject("revoked_at", OffsetDateTime.class))))
                .optional().orElseThrow(Sessions::ended);
        var now = Instant.now();
        if (stored.revokedAt() != null || stored.expiresAt().isBefore(now)) {
            throw ended();
        }
        if (stored.rotatedAt() != null && stored.rotatedAt().plus(REPEAT_ALLOWED).isBefore(now)) {
            revoke(stored.familyId());
            audit.record(new AuditRecorder.Entry(stored.userId(), null, "SESSION_TOKEN_REUSED", "USER", stored.userId(), null, null));
            throw ended();
        }
        var account = accounts.find(stored.userId()).orElseThrow(Sessions::ended);
        requireActive(account);
        jdbc.sql("UPDATE refresh_tokens SET rotated_at = coalesce(rotated_at, now()) WHERE id = ?").param(stored.id()).update();
        // Staff log in again after twelve hours, however active they are.
        return issue(account, stored.familyId(), stored.secondFactor(), stored.secondFactor() ? stored.expiresAt() : now.plus(LIFETIME));
    }

    @Transactional
    void end(String token) {
        jdbc.sql("SELECT family_id FROM refresh_tokens WHERE token_hash = ?").param(Hashes.sha256(token))
                .query(UUID.class).optional().ifPresent(this::revoke);
    }

    private Session issue(Account account, UUID family, boolean secondFactor, Instant expiresAt) {
        var bytes = new byte[32];
        random.nextBytes(bytes);
        var token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        jdbc.sql("INSERT INTO refresh_tokens (user_id, family_id, token_hash, second_factor, expires_at) VALUES (?, ?, ?, ?, ?)")
                .params(account.id(), family, Hashes.sha256(token), secondFactor, expiresAt.atOffset(ZoneOffset.UTC)).update();
        return new Session(accessTokens.issue(account.id(), roles(account.id(), secondFactor)), token, expiresAt);
    }

    /** An SMS code alone never gives staff rights. */
    private List<String> roles(UUID userId, boolean secondFactor) {
        return jdbc.sql("SELECT role_code FROM user_roles WHERE user_id = ? ORDER BY role_code").param(userId)
                .query(String.class).list().stream().filter(role -> secondFactor || !STAFF.contains(role)).toList();
    }

    @Transactional
    void endAll(UUID userId) {
        jdbc.sql("UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = ? AND revoked_at IS NULL").param(userId).update();
    }

    private void revoke(UUID family) {
        jdbc.sql("UPDATE refresh_tokens SET revoked_at = now() WHERE family_id = ? AND revoked_at IS NULL").param(family).update();
    }

    private static void requireActive(Account account) {
        if (!account.isActive()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "ACCOUNT_SUSPENDED", "This account is suspended. Please contact support.");
        }
    }

    private static ApiException ended() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_ENDED", "Please log in again.");
    }

    private static Instant instant(OffsetDateTime time) {
        return time == null ? null : time.toInstant();
    }
}
