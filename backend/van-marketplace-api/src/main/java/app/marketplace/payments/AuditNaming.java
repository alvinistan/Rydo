package app.marketplace.payments;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "paymentsAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames paymentAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("PAYMENT"), "payments r", "'LKR ' || to_char(r.amount, 'FM999,999,990.00')", null);
    }
}
