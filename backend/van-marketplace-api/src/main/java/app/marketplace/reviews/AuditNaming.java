package app.marketplace.reviews;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "reviewsAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames reviewAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("REVIEW"), "reviews r", "r.rating || ' / 5'", null);
    }
}
