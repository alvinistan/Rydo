package app.marketplace.identity;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.SecretBox;
import app.marketplace.users.Account;
import app.marketplace.users.Accounts;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Login of staff: email, password and a code from an authenticator app. */
@Service
class StaffLogin {

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final Sessions sessions;
    private final SecretBox box;
    private final AuditRecorder audit;
    private final String brand;
    private final BCryptPasswordEncoder hasher = new BCryptPasswordEncoder(12);
    /** Compared when the email is unknown, so that the answer takes as long as for a known one. */
    private final String unknownHash = hasher.encode(UUID.randomUUID().toString());

    StaffLogin(
            JdbcClient jdbc, Accounts accounts, Sessions sessions, SecretBox box, AuditRecorder audit,
            MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.sessions = sessions;
        this.box = box;
        this.audit = audit;
        this.brand = properties.brand().name();
    }

    /** Either a session, or what the person must do next: enter a code, or set up the authenticator app first. */
    record Result(Sessions.Session session, String setupSecret, String setupUri) {
        boolean needsCode() {
            return session == null;
        }
    }

    private record Factor(byte[] secretEncrypted, Instant confirmedAt, long lastUsedStep) {}

    @Transactional(noRollbackFor = ApiException.class)
    Result login(String email, String password, String code) {
        var name = email.trim().toLowerCase(Locale.ROOT);
        var account = accounts.findByEmail(name).orElse(null);
        var hash = account == null ? null : accounts.passwordHash(account.id()).orElse(null);
        if (!hasher.matches(password, hash == null ? unknownHash : hash) || hash == null) {
            if (account != null) {
                log(account, "STAFF_LOGIN_FAILED");
            }
            throw wrong("LOGIN_WRONG", "The email or the password is wrong.");
        }
        var factor = factor(account.id());
        if (code == null || code.isBlank()) {
            if (factor.confirmedAt() != null) {
                return new Result(null, null, null);
            }
            var secret = Totp.base32(box.open(factor.secretEncrypted()));
            return new Result(null, secret, "otpauth://totp/%s?secret=%s&issuer=%s".formatted(encode(brand + ":" + name), secret, encode(brand)));
        }
        var step = Totp.matchingStep(box.open(factor.secretEncrypted()), code, Instant.now(), factor.lastUsedStep());
        if (step.isEmpty()) {
            log(account, "STAFF_LOGIN_FAILED");
            throw wrong("CODE_WRONG", "The code is wrong or was used before.");
        }
        jdbc.sql("UPDATE second_factors SET last_used_step = ?, confirmed_at = coalesce(confirmed_at, now()) WHERE user_id = ?")
                .params(step.getAsLong(), account.id()).update();
        var session = sessions.start(account, true);
        log(account, "STAFF_LOGIN");
        return new Result(session, null, null);
    }

    private Factor factor(UUID userId) {
        var secret = new byte[20];
        new SecureRandom().nextBytes(secret);
        jdbc.sql("INSERT INTO second_factors (user_id, secret_encrypted) VALUES (?, ?) ON CONFLICT DO NOTHING")
                .params(userId, box.seal(secret)).update();
        return jdbc.sql("SELECT secret_encrypted, confirmed_at, last_used_step FROM second_factors WHERE user_id = ? FOR UPDATE").param(userId)
                .query((row, n) -> new Factor(
                        row.getBytes("secret_encrypted"),
                        row.getTimestamp("confirmed_at") == null ? null : row.getTimestamp("confirmed_at").toInstant(),
                        row.getLong("last_used_step")))
                .single();
    }

    private void log(Account account, String action) {
        audit.record(new AuditRecorder.Entry(account.id(), null, action, "USER", account.id(), null, null));
    }

    private static ApiException wrong(String code, String message) {
        return new ApiException(HttpStatus.UNAUTHORIZED, code, message);
    }

    private static String encode(String text) {
        return URLEncoder.encode(text, StandardCharsets.UTF_8).replace("+", "%20");
    }

    private static void checkPassword(String password) {
        if (password.length() < 12 || password.getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new IllegalStateException("FIRST_ADMIN_PASSWORD must have 12 to 72 characters");
        }
    }

    /** Only for people who can change the settings of the server. */
    @Transactional
    void recoverAdmin(String email, String password) {
        checkPassword(password);
        var account = accounts.findByEmail(email.trim())
                .filter(found -> jdbc.sql("SELECT EXISTS (SELECT 1 FROM user_roles WHERE user_id = ? AND role_code = 'ADMIN')")
                        .param(found.id()).query(Boolean.class).single())
                .orElseThrow(() -> new IllegalStateException("FIRST_ADMIN_RECOVER: there is no admin with this email"));
        accounts.changePassword(account.id(), hasher.encode(password));
        jdbc.sql("DELETE FROM second_factors WHERE user_id = ?").param(account.id()).update();
        sessions.endAll(account.id());
        audit.record(new AuditRecorder.Entry(null, "SYSTEM", "ADMIN_RECOVERED", "USER", account.id(), null, null));
    }

    /** Creates an admin, unless there is one already. */
    @Transactional
    boolean createFirstAdmin(String email, String password) {
        checkPassword(password);
        // Only one server may do this at a time.
        jdbc.sql("SELECT 1 FROM roles WHERE code = 'ADMIN' FOR UPDATE").query(Integer.class).single();
        if (jdbc.sql("SELECT EXISTS (SELECT 1 FROM user_roles WHERE role_code = 'ADMIN')").query(Boolean.class).single()) {
            return false;
        }
        var account = accounts.createWithPassword(email.trim().toLowerCase(Locale.ROOT), hasher.encode(password));
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, 'ADMIN')").param(account.id()).update();
        audit.record(new AuditRecorder.Entry(null, "SYSTEM", "FIRST_ADMIN_CREATED", "USER", account.id(), null, null));
        return true;
    }
}
