package app.marketplace.users;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.SecretBox;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Finds people for the team. The number of an identity card is stored encrypted, and only its last characters are ever shown. */
@Service
@Transactional
public class People {

    /** @param nicEnding the last characters of the identity card number, or null when the person gave none */
    public record Person(UUID id, String fullName, String phone, String nicEnding, Instant createdAt) {}

    private static final Pattern OLD = Pattern.compile("\\d{9}[VX]");
    private static final Pattern NEW = Pattern.compile("(19|20)\\d{10}");
    private static final String SELECT = "SELECT id, full_name, phone, nic_ending, created_at FROM users ";

    private final JdbcClient jdbc;
    private final SecretBox secrets;

    People(JdbcClient jdbc, SecretBox secrets) {
        this.jdbc = jdbc;
        this.secrets = secrets;
    }

    @Transactional(readOnly = true)
    public Optional<Person> find(UUID id) {
        return jdbc.sql(SELECT + "WHERE id = ?").param(id).query(Person.class).optional();
    }

    /** @param phone as people write it: 0771234567, 94771234567 or +94 77 123 4567 */
    @Transactional(readOnly = true)
    public List<Person> byPhone(String phone) {
        var digits = phone.replaceAll("\\D", "");
        var full = digits.startsWith("0") ? "94" + digits.substring(1) : digits;
        if (!full.matches("[1-9]\\d{7,14}")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "PHONE_WRONG", "This is not a complete mobile number.");
        }
        return jdbc.sql(SELECT + "WHERE phone = ?").param("+" + full).query(Person.class).list();
    }

    /** Several accounts can have given the same number. */
    @Transactional(readOnly = true)
    public List<Person> byNic(String nic) {
        return jdbc.sql(SELECT + "WHERE nic_fingerprint = ? ORDER BY created_at LIMIT 20").param(fingerprint(clean(nic))).query(Person.class).list();
    }

    void saveNic(UUID id, String nic) {
        var number = clean(nic);
        jdbc.sql("UPDATE users SET nic_sealed = ?, nic_fingerprint = ?, nic_ending = ?, updated_at = now() WHERE id = ?")
                .params(secrets.sealText(number), fingerprint(number), number.substring(number.length() - 4), id).update();
    }

    void removeNic(UUID id) {
        jdbc.sql("UPDATE users SET nic_sealed = NULL, nic_fingerprint = NULL, nic_ending = NULL, updated_at = now() WHERE id = ?").param(id).update();
    }

    private String fingerprint(String number) {
        return secrets.fingerprint("nic:" + sameForm(number));
    }

    /** The old number 851234567V and the new number 198512304567 belong to the same card holder. */
    static String sameForm(String number) {
        return number.length() == 10 ? "19" + number.substring(0, 5) + "0" + number.substring(5, 9) : number;
    }

    static String clean(String nic) {
        var number = nic.replaceAll("[\\s-]", "").toUpperCase(Locale.ROOT);
        if (OLD.matcher(number).matches() || NEW.matcher(number).matches()) {
            // The day of birth in the year, with 500 more for women.
            var day = Integer.parseInt(sameForm(number).substring(4, 7)) % 500;
            if (day >= 1 && day <= 366) {
                return number;
            }
        }
        throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "NIC_WRONG", "This is not a number of a Sri Lankan identity card.");
    }
}
