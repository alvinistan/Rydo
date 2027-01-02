package app.marketplace.users;

import app.marketplace.common.security.AccountStatus;
import java.util.Collection;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What other modules may ask about and do with accounts. */
@Service
@Transactional
public class Accounts implements AccountStatus {

    private static final String COLUMNS = "id, phone, email, full_name, locale, status";

    private final JdbcClient jdbc;

    Accounts(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Two first logins of one number at the same moment still make one account. */
    public Account findOrCreateByPhone(String phone, String locale) {
        jdbc.sql("INSERT INTO users (phone, locale) VALUES (?, ?) ON CONFLICT (phone) DO NOTHING").params(phone, locale).update();
        return jdbc.sql("SELECT " + COLUMNS + " FROM users WHERE phone = ?").param(phone).query(Account.class).single();
    }

    @Transactional(readOnly = true)
    public Optional<Account> find(UUID id) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM users WHERE id = ?").param(id).query(Account.class).optional();
    }

    @Transactional(readOnly = true)
    public Optional<Account> findByEmail(String email) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM users WHERE lower(email) = lower(?)").param(email).query(Account.class).optional();
    }

    @Override
    @Transactional(readOnly = true)
    public boolean isActive(UUID userId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM users WHERE id = ? AND status = 'ACTIVE')").param(userId).query(Boolean.class).single();
    }

    /** Null when the person logs in with SMS codes only. */
    @Transactional(readOnly = true)
    public Optional<String> passwordHash(UUID id) {
        return jdbc.sql("SELECT password_hash FROM users WHERE id = ? AND password_hash IS NOT NULL").param(id).query(String.class).optional();
    }

    public Account createWithPassword(String email, String passwordHash) {
        return jdbc.sql("INSERT INTO users (email, password_hash) VALUES (?, ?) RETURNING " + COLUMNS)
                .params(email, passwordHash).query(Account.class).single();
    }

    /** For a colleague who chooses the password later. */
    public Account createStaff(String email, String fullName) {
        return jdbc.sql("INSERT INTO users (email, full_name) VALUES (?, ?) RETURNING " + COLUMNS).params(email, fullName).query(Account.class).single();
    }

    /** Opens the account of a former colleague again. */
    public void reopen(UUID id, String fullName) {
        jdbc.sql("UPDATE users SET status = 'ACTIVE', full_name = ?, updated_at = now() WHERE id = ?").params(fullName, id).update();
    }

    /** Nobody can log in with the password until there is a new one. */
    public void removePassword(UUID id) {
        jdbc.sql("UPDATE users SET password_hash = NULL, updated_at = now() WHERE id = ?").param(id).update();
    }

    /** Ends at once what the person can do. An account with a phone number is also used as a passenger and stays open. */
    public void closeStaff(UUID id) {
        jdbc.sql("UPDATE users SET password_hash = NULL, status = CASE WHEN phone IS NULL THEN 'CLOSED' ELSE status END, updated_at = now() WHERE id = ?").param(id).update();
    }

    public void changePassword(UUID id, String passwordHash) {
        jdbc.sql("UPDATE users SET password_hash = ?, updated_at = now() WHERE id = ?").params(passwordHash, id).update();
    }

    /** Names to show to staff. Accounts without a name appear with their email. */
    @Transactional(readOnly = true)
    public Map<UUID, String> names(Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return jdbc.sql("SELECT id, coalesce(full_name, email, '') AS name FROM users WHERE id IN (:ids)").param("ids", ids)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getString("name")))
                .list().stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    /** Only names that people have given themselves. */
    @Transactional(readOnly = true)
    public Map<UUID, String> givenNames(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql("SELECT id, full_name FROM users WHERE id IN (:ids) AND full_name IS NOT NULL").param("ids", ids)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getString("full_name")))
                .list().stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    Account update(UUID id, String fullName, String locale) {
        return jdbc.sql("UPDATE users SET full_name = ?, locale = ?, updated_at = now() WHERE id = ? RETURNING " + COLUMNS)
                .params(fullName, locale, id).query(Account.class).single();
    }
}
