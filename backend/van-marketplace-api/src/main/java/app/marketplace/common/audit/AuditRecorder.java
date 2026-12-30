package app.marketplace.common.audit;

import java.util.Map;
import java.util.UUID;

/**
 * Records privileged and sensitive actions. The entry joins the caller's transaction, so an action and its
 * audit record are saved together or not at all.
 */
public interface AuditRecorder {

    void record(Entry entry);

    /**
     * @param actorId who acted, or null for the system
     * @param before  relevant values before the change, or null
     * @param after   relevant values after the change, or null
     */
    record Entry(
            UUID actorId,
            String actorRole,
            String action,
            String entityType,
            UUID entityId,
            Map<String, ?> before,
            Map<String, ?> after) {}
}
