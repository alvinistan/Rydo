package app.marketplace.identity;

import app.marketplace.common.error.ApiException;
import app.marketplace.notifications.SmsSender;
import app.marketplace.users.Accounts;
import java.security.SecureRandom;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Login with a mobile number. A new number gets a passenger account. */
@Service
class SmsLogin {

    static final Duration RESEND_AFTER = Duration.ofMinutes(1);
    static final Duration VALID_FOR = Duration.ofMinutes(5);
    private static final int MAX_ATTEMPTS = 5;

    /** Tamil and Sinhala messages cost double above 70 characters. */
    private static final Map<String, String> TEXTS = Map.of(
            "en", "%s is your login code. It works for 5 minutes. Never share it with anyone.",
            "ta", "%s உங்கள் உள்நுழைவுக் குறியீடு. யாரிடமும் பகிர வேண்டாம்.",
            "si", "%s ඔබේ පිවිසුම් කේතයයි. කිසිවෙකුට නොදෙන්න.");

    private final JdbcClient jdbc;
    private final SmsSender sms;
    private final Accounts accounts;
    private final Sessions sessions;
    private final SecureRandom random = new SecureRandom();
    /** A 6-digit code is short, so its stored form is slow to guess. */
    private final BCryptPasswordEncoder hasher = new BCryptPasswordEncoder(8);

    SmsLogin(JdbcClient jdbc, SmsSender sms, Accounts accounts, Sessions sessions) {
        this.jdbc = jdbc;
        this.sms = sms;
        this.accounts = accounts;
        this.sessions = sessions;
    }

    /** The answer is the same for known and unknown numbers. */
    @Transactional
    void request(String phone, String locale) {
        var code = "%06d".formatted(random.nextInt(1_000_000));
        jdbc.sql("UPDATE otp_challenges SET consumed_at = now() WHERE phone = ? AND purpose = 'LOGIN' AND consumed_at IS NULL")
                .param(phone).update();
        jdbc.sql("INSERT INTO otp_challenges (phone, purpose, code_hash, expires_at) VALUES (?, 'LOGIN', ?, now() + make_interval(secs => ?))")
                .params(phone, hasher.encode(code), VALID_FOR.toSeconds()).update();
        sms.send(phone, TEXTS.get(locale).formatted(code));
    }

    private record Challenge(UUID id, String codeHash) {}

    @Transactional(noRollbackFor = ApiException.class)
    Sessions.Session verify(String phone, String code, String locale) {
        var challenge = jdbc.sql("""
                UPDATE otp_challenges SET attempts = attempts + 1
                WHERE phone = ? AND purpose = 'LOGIN' AND consumed_at IS NULL AND expires_at > now() AND attempts < ?
                RETURNING id, code_hash
                """)
                .params(phone, MAX_ATTEMPTS).query(Challenge.class).optional().orElseThrow(SmsLogin::wrong);
        if (!hasher.matches(code, challenge.codeHash())) {
            throw wrong();
        }
        jdbc.sql("UPDATE otp_challenges SET consumed_at = now() WHERE id = ?").param(challenge.id()).update();
        var account = accounts.findOrCreateByPhone(phone, locale);
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, 'PASSENGER') ON CONFLICT DO NOTHING").param(account.id()).update();
        return sessions.start(account, false);
    }

    private static ApiException wrong() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "CODE_WRONG", "The code is wrong or too old. Ask for a new one.");
    }
}
