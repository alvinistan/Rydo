package app.marketplace.support;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Text messages to the phones of the team, for when nobody has the admin website open. */
@Service
@Transactional
public class TeamAlarm {

    private static final int MOST_PHONES = 10;

    record Phone(UUID id, String name, String phone, String locale) {}

    private record Waiting(String reference) {}

    private final JdbcClient jdbc;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    TeamAlarm(JdbcClient jdbc, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.audit = audit;
        this.events = events;
    }

    /**
     * At once, and again after 5 and 10 minutes while nobody has taken the emergency. Not in the request of the person, who
     * must not wait for the text messages.
     */
    @Scheduled(fixedDelayString = "${EMERGENCY_CHECK:PT5S}", initialDelayString = "${EMERGENCY_CHECK:PT5S}")
    public void ring() {
        var waiting = jdbc.sql("""
                UPDATE support_tickets SET alarms = alarms + 1, alarmed_at = now()
                WHERE topic = 'EMERGENCY' AND status = 'OPEN' AND taken_at IS NULL AND alarms < 3 AND (alarmed_at IS NULL OR alarmed_at <= now() - interval '5 minutes')
                RETURNING reference
                """).query(Waiting.class).list();
        if (waiting.isEmpty()) {
            return;
        }
        var phones = phones();
        waiting.forEach(one -> phones.forEach(phone -> events.publishEvent(new EmergencyWaits(phone.phone(), phone.locale(), one.reference()))));
    }

    @Transactional(readOnly = true)
    List<Phone> phones() {
        return jdbc.sql("SELECT id, name, phone, locale FROM emergency_phones ORDER BY created_at, id").query(Phone.class).list();
    }

    List<Phone> add(String name, String phone, String locale) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('emergency_phones'))").query((row, n) -> 1).single();
        if (phones().size() >= MOST_PHONES) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_PHONES", "There can be at most " + MOST_PHONES + " phones.");
        }
        var id = jdbc.sql("INSERT INTO emergency_phones (name, phone, locale, added_by) VALUES (?, ?, ?, ?) ON CONFLICT (phone) DO NOTHING RETURNING id")
                .params(name.strip(), phone, locale, CurrentUser.id()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "PHONE_KNOWN", "This number is on the list already."));
        log("ADDED", id, null, Map.of("name", name.strip()));
        return phones();
    }

    void remove(UUID id) {
        var name = jdbc.sql("DELETE FROM emergency_phones WHERE id = ? RETURNING name").param(id).query(String.class).optional();
        name.ifPresent(known -> log("REMOVE", id, Map.of("name", known), null));
    }

    private void log(String action, UUID id, Map<String, ?> before, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "EMERGENCY_PHONE", id, before, after));
    }
}
