package app.marketplace.common.live;

import app.marketplace.common.security.SecretBox;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Lets an app that may see something open a live connection to it. Browsers cannot send the login with a WebSocket. */
@Component
public class LiveTickets {

    record Subject(String kind, UUID id) {}

    private static final Duration VALID = Duration.ofMinutes(1);

    private final SecretBox secrets;

    LiveTickets(SecretBox secrets) {
        this.secrets = secrets;
    }

    /** The caller has checked that the person may see it. */
    public String issue(String kind, UUID id) {
        var text = kind + "." + id + "." + Instant.now().plus(VALID).getEpochSecond();
        return text + "." + sign(text);
    }

    Optional<Subject> read(String ticket) {
        var end = ticket.lastIndexOf('.');
        if (end < 0 || !MessageDigest.isEqual(sign(ticket.substring(0, end)).getBytes(), ticket.substring(end + 1).getBytes())) {
            return Optional.empty();
        }
        var parts = ticket.substring(0, end).split("\\.");
        return Instant.now().getEpochSecond() > Long.parseLong(parts[2]) ? Optional.empty() : Optional.of(new Subject(parts[0], UUID.fromString(parts[1])));
    }

    private String sign(String text) {
        return secrets.fingerprint("live:" + text);
    }
}
