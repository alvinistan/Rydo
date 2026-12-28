package app.marketplace.audit;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.logging.SensitiveText;
import app.marketplace.common.web.RequestIdFilter;
import java.util.Map;
import org.slf4j.MDC;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.json.JsonMapper;

@Component
class JdbcAuditRecorder implements AuditRecorder {

    private final JdbcClient jdbc;
    private final JsonMapper json;

    JdbcAuditRecorder(JdbcClient jdbc, JsonMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void record(Entry entry) {
        jdbc.sql("""
                INSERT INTO audit_logs (actor_id, actor_role, action, entity_type, entity_id, before_state, after_state, request_id)
                VALUES (:actorId, :actorRole, :action, :entityType, :entityId, CAST(:before AS jsonb), CAST(:after AS jsonb), :requestId)
                """)
                .param("actorId", entry.actorId())
                .param("actorRole", entry.actorRole())
                .param("action", entry.action())
                .param("entityType", entry.entityType())
                .param("entityId", entry.entityId())
                .param("before", toJson(entry.before()))
                .param("after", toJson(entry.after()))
                .param("requestId", MDC.get(RequestIdFilter.MDC_KEY))
                .update();
    }

    private String toJson(Map<String, ?> state) {
        return state == null ? null : SensitiveText.mask(json.writeValueAsString(state));
    }
}
