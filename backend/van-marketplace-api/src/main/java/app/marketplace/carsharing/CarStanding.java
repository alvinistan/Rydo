package app.marketplace.carsharing;

import app.marketplace.carsharing.CarPersonTold.What;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Warnings of the team, and passengers who cannot book shared cars any more. Whether somebody was reported is the question of the caller. */
@Service
@Transactional(propagation = Propagation.MANDATORY)
public class CarStanding {

    /**
     * @param carOwnerId the registration of somebody who shares a car, or null
     * @param suspended the registration is suspended
     * @param barredReason why the person cannot book as a passenger, or null
     */
    public record Standing(UUID userId, int ownerWarnings, int passengerWarnings, UUID carOwnerId, boolean suspended, String barredReason) {}

    private final JdbcClient jdbc;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    CarStanding(JdbcClient jdbc, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public Map<UUID, Standing> of(Collection<UUID> people) {
        return people.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT u.id AS user_id, (SELECT count(*) FROM cs_warnings w WHERE w.user_id = u.id AND w.as_owner)::int AS owner_warnings,
                  (SELECT count(*) FROM cs_warnings w WHERE w.user_id = u.id AND NOT w.as_owner)::int AS passenger_warnings,
                  p.owner_id AS car_owner_id, coalesce(p.status = 'SUSPENDED', false) AS suspended, b.reason AS barred_reason
                FROM users u LEFT JOIN owners o ON o.user_id = u.id LEFT JOIN cs_owner_profiles p ON p.owner_id = o.id LEFT JOIN cs_barred_passengers b ON b.user_id = u.id
                WHERE u.id IN (:people)
                """).param("people", people).query(Standing.class).list().stream().collect(Collectors.toMap(Standing::userId, one -> one));
    }

    public void warn(UUID person, boolean asOwner, String text) {
        notMyself(person);
        jdbc.sql("INSERT INTO cs_warnings (user_id, as_owner, body, warned_by) VALUES (?, ?, ?, ?)").params(person, asOwner, text, CurrentUser.id()).update();
        record(person, "WARN", Map.of("reason", text));
        events.publishEvent(new CarPersonTold(person, asOwner, What.WARNED, text));
    }

    /** Seats that are paid stay paid. Price offers that are open come to nothing. */
    public void bar(UUID person, String reason) {
        notMyself(person);
        if (jdbc.sql("INSERT INTO cs_barred_passengers (user_id, reason, barred_by) VALUES (?, ?, ?) ON CONFLICT DO NOTHING").params(person, reason, CurrentUser.id()).update() > 0) {
            record(person, "BAR", Map.of("reason", reason));
            events.publishEvent(new CarPersonTold(person, false, What.BARRED, reason));
        }
    }

    public void allow(UUID person) {
        if (jdbc.sql("DELETE FROM cs_barred_passengers WHERE user_id = ?").param(person).update() > 0) {
            record(person, "ALLOW", Map.of());
            events.publishEvent(new CarPersonTold(person, false, What.ALLOWED, null));
        }
    }

    private static void notMyself(UUID person) {
        if (person.equals(CurrentUser.id())) {
            throw new ApiException(HttpStatus.CONFLICT, "OWN_CASE", "Somebody else has to decide about you.");
        }
    }

    private void record(UUID person, String action, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "USER", person, null, after));
    }
}
