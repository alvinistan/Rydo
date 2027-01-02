package app.marketplace.identity;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.users.Accounts;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Colleagues who can use the admin website. Every one of them is an admin. An admin never learns the password of a
 * colleague: the colleague chooses it with a link that works once.
 */
@Service
class StaffAccounts {

    static final Duration LINK_VALID = Duration.ofDays(2);

    enum State { ACTIVE, INVITED, EXPIRED }

    record Member(UUID id, String name, String email, State state, Instant invitedUntil, Instant lastLogin, Instant since) {}

    record Link(String token, Instant validUntil) {}

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final StaffLogin login;
    private final Sessions sessions;
    private final RateLimiter limits;
    private final AuditRecorder audit;
    private final SecureRandom random = new SecureRandom();

    StaffAccounts(JdbcClient jdbc, Accounts accounts, StaffLogin login, Sessions sessions, RateLimiter limits, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.login = login;
        this.sessions = sessions;
        this.limits = limits;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    List<Member> all() {
        return jdbc.sql("""
                SELECT u.id, u.full_name AS name, coalesce(u.email, u.phone) AS email,
                  CASE WHEN u.password_hash IS NOT NULL THEN 'ACTIVE' WHEN i.expires_at > now() THEN 'INVITED' ELSE 'EXPIRED' END AS state,
                  i.expires_at AS invited_until, (SELECT max(t.created_at) FROM refresh_tokens t WHERE t.user_id = u.id AND t.second_factor) AS last_login, r.granted_at AS since
                FROM user_roles r JOIN users u ON u.id = r.user_id LEFT JOIN staff_invitations i ON i.user_id = u.id
                WHERE r.role_code = 'ADMIN' AND u.status = 'ACTIVE' ORDER BY r.granted_at, u.id
                """).query(Member.class).list();
    }

    @Transactional(noRollbackFor = ApiException.class)
    Link invite(String name, String typed, String code) {
        confirm(code);
        var email = typed.strip().toLowerCase(Locale.ROOT);
        var known = accounts.findByEmail(email).orElse(null);
        // Only a former colleague comes back. The account of a customer never becomes one of the staff.
        if (known != null && (known.isActive() || known.phone() != null)) {
            throw new ApiException(HttpStatus.CONFLICT, "EMAIL_IN_USE", "There is an account with this email already.");
        }
        UUID id;
        if (known == null) {
            id = accounts.createStaff(email, name.strip()).id();
        } else {
            id = known.id();
            accounts.reopen(id, name.strip());
        }
        jdbc.sql("INSERT INTO user_roles (user_id, role_code, granted_by) VALUES (?, 'ADMIN', ?)").params(id, CurrentUser.id()).update();
        log("STAFF_ADDED", id);
        return link(id);
    }

    /** For somebody who lost the password or the authenticator app, or whose link was too old. The old login ends at once. */
    @Transactional(noRollbackFor = ApiException.class)
    Link newLink(UUID id, String code) {
        confirm(code);
        colleague(id);
        accounts.removePassword(id);
        login.forgetFactor(id);
        sessions.endAll(id);
        log("STAFF_LINK", id);
        return link(id);
    }

    @Transactional(noRollbackFor = ApiException.class)
    void remove(UUID id, String code) {
        confirm(code);
        colleague(id);
        jdbc.sql("DELETE FROM staff_invitations WHERE user_id = ?").param(id).update();
        jdbc.sql("DELETE FROM user_roles WHERE user_id = ? AND role_code = 'ADMIN'").param(id).update();
        accounts.closeStaff(id);
        login.forgetFactor(id);
        sessions.endAll(id);
        log("STAFF_REMOVED", id);
    }

    /** @return the email to log in with */
    @Transactional
    String accept(String token, String password) {
        if (!StaffLogin.goodPassword(password)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "PASSWORD_WEAK", "Choose a password with 12 to 72 characters.");
        }
        var id = jdbc.sql("DELETE FROM staff_invitations WHERE token_hash = ? AND expires_at > now() RETURNING user_id").param(Hashes.sha256(token)).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "LINK_NOT_VALID", "This link was used already or is too old."));
        login.newPassword(id, password);
        audit.record(new AuditRecorder.Entry(id, "ADMIN", "STAFF_PASSWORD_SET", "USER", id, null, null));
        return accounts.find(id).orElseThrow().email();
    }

    private Link link(UUID id) {
        var bytes = new byte[32];
        random.nextBytes(bytes);
        var token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        var until = Instant.now().plus(LINK_VALID);
        jdbc.sql("""
                INSERT INTO staff_invitations (user_id, token_hash, expires_at, created_by) VALUES (?, ?, ?, ?)
                ON CONFLICT (user_id) DO UPDATE SET token_hash = EXCLUDED.token_hash, expires_at = EXCLUDED.expires_at, created_by = EXCLUDED.created_by, created_at = now()
                """).params(id, Hashes.sha256(token), until.atOffset(ZoneOffset.UTC), CurrentUser.id()).update();
        return new Link(token, until);
    }

    private void confirm(String code) {
        var me = CurrentUser.id();
        limits.hit("staff-confirm", me.toString(), 10, Duration.ofMinutes(15));
        login.confirm(me, code);
        // One change at a time, so that two admins cannot remove each other at the same moment.
        jdbc.sql("SELECT 1 FROM roles WHERE code = 'ADMIN' FOR UPDATE").query(Integer.class).single();
        if (!isAdmin(me)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "You do not have access to this.");
        }
    }

    /** Nobody changes the own access here, so there is always an admin left. */
    private void colleague(UUID id) {
        if (id.equals(CurrentUser.id())) {
            throw new ApiException(HttpStatus.CONFLICT, "STAFF_SELF", "Ask another admin to do this for you.");
        }
        if (!isAdmin(id)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "STAFF_NOT_FOUND", "There is no such colleague.");
        }
    }

    private boolean isAdmin(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM user_roles WHERE user_id = ? AND role_code = 'ADMIN')").param(id).query(Boolean.class).single();
    }

    private void log(String action, UUID id) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "USER", id, null, Map.of()));
    }
}
