package app.marketplace.drivers;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "driversAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames driverAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("DRIVER"), "drivers r", "r.full_name", "r.full_name ILIKE :text");
    }
}
