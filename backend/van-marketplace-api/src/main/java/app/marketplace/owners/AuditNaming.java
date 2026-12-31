package app.marketplace.owners;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "ownersAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames ownerAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("OWNER", "CAR_OWNER"), "owners r", "r.display_name", "r.display_name ILIKE :text");
    }

    @Bean
    AuditNames bankAccountAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("BANK_ACCOUNT"), "owner_bank_accounts r JOIN owners o ON o.id = r.owner_id", "o.display_name || ', ' || r.account_last4", "o.display_name ILIKE :text");
    }
}
