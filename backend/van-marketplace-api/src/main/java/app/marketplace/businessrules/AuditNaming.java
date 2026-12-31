package app.marketplace.businessrules;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "businessrulesAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames ruleAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("BUSINESS_RULE"), "business_rules r", "r.rule_key", null);
    }
}
