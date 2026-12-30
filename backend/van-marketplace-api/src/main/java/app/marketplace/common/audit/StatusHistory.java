package app.marketplace.common.audit;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Every change of state of a trip, a booking or a payment. The database keeps the rows as they were written. */
@Component
public class StatusHistory {

    public enum Kind { TRIP, BOOKING, PAYMENT, REFUND, SETTLEMENT, PRIVATE_HIRE, CHARGE, CAR_BOOKING }

    private final JdbcClient jdbc;

    StatusHistory(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** @param actorId null when the system did it */
    public void record(Kind kind, UUID id, String from, String to, UUID actorId, String reason) {
        jdbc.sql("INSERT INTO status_history (entity_type, entity_id, from_status, to_status, actor_id, reason) VALUES (:kind, :id, :from, :to, :actor, :reason)")
                .param("kind", kind.name()).param("id", id).param("from", from).param("to", to)
                .param("actor", actorId, java.sql.Types.OTHER).param("reason", reason).update();
    }
}
