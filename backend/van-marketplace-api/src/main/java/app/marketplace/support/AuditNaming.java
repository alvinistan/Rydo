package app.marketplace.support;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "supportAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames helpAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("HELP"), "support_tickets r", "r.reference", "r.reference ILIKE :text");
    }
}
