package app.marketplace.locations;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "locationsAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames locationAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("LOCATION"), "locations r", "r.name_en", "r.name_en ILIKE :text");
    }
}
