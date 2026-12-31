package app.marketplace.vehicles;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "vehiclesAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames vehicleAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("VEHICLE", "SHARED_CAR"), "vehicles r", "r.registration_number", "r.registration_number ILIKE :text");
    }
}
