package app.marketplace.settlements;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "settlementsAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames settlementAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("SETTLEMENT"), "settlements r", "'LKR ' || to_char(r.net_amount, 'FM999,999,990.00')", null);
    }

    @Bean
    AuditNames payoutHoldAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("PAYOUT_HOLD"), "payout_holds r JOIN owners o ON o.id = r.owner_id", "o.display_name", "o.display_name ILIKE :text");
    }

    @Bean
    AuditNames payoutAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("PAYOUT"), "payouts r", "r.reference", "r.reference ILIKE :text");
    }
}
