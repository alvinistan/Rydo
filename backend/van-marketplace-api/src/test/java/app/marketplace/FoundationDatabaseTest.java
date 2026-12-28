package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import app.marketplace.common.audit.AuditRecorder;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.transaction.IllegalTransactionStateException;
import org.springframework.transaction.annotation.Transactional;

@IntegrationTest
class FoundationDatabaseTest {

    @Autowired
    JdbcClient jdbc;

    @Autowired
    AuditRecorder audit;

    private final UUID entity = UUID.randomUUID();
    private final AuditRecorder.Entry entry = new AuditRecorder.Entry(
            null, "SYSTEM", "TEST", "TEST", entity, null, Map.of("phone", "+94771234567", "seats", 14));

    @Test
    void postgisWorks() {
        var metres = jdbc.sql("""
                SELECT ST_Distance(ST_MakePoint(80.0255, 9.6615)::geography, ST_MakePoint(79.8612, 6.9271)::geography)
                """).query(Double.class).single();
        assertThat(metres).isBetween(300_000.0, 306_000.0);
    }

    @Test
    @Transactional
    void auditEntriesAreSavedAndMasked() {
        audit.record(entry);
        var after = jdbc.sql("SELECT after_state::text FROM audit_logs WHERE entity_id = ?")
                .param(entity).query(String.class).single();
        assertThat(after).contains("\"seats\": 14", "[phone ..67]").doesNotContain("771234567");
    }

    @Test
    @Transactional
    void auditEntriesCannotBeChanged() {
        audit.record(entry);
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM audit_logs WHERE entity_id = ?").param(entity).update())
                .hasMessageContaining("append-only");
    }

    @Test
    void auditNeedsATransaction() {
        assertThatThrownBy(() -> audit.record(entry)).isInstanceOf(IllegalTransactionStateException.class);
    }
}
