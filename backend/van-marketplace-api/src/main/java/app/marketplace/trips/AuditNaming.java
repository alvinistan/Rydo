package app.marketplace.trips;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "tripsAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames tripAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("TRIP"), "trips r", "r.reference", "r.reference ILIKE :text");
    }
}
