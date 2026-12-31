package app.marketplace.users;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "usersAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames userAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("USER", "EMERGENCY_CONTACT"), "users r", "coalesce(r.full_name, r.email, r.phone)", "r.full_name ILIKE :text OR r.email ILIKE :text OR r.phone LIKE '%' || :digits");
    }
}
