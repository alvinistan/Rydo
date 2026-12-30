package app.marketplace.owners;

import app.marketplace.common.security.SecretBox;
import java.util.Collection;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The bank accounts that earnings are sent to. */
@Service
@Transactional(readOnly = true)
public class PayoutAccounts {

    public record Account(UUID id, String bank, String endsWith) {}

    /** @param number the whole account number, only for the list that goes to the bank */
    public record Full(String bankCode, String bank, String branchCode, String branch, String holder, String number) {}

    private final JdbcClient jdbc;
    private final SecretBox box;

    PayoutAccounts(JdbcClient jdbc, SecretBox box) {
        this.jdbc = jdbc;
        this.box = box;
    }

    /** The approved account. A newer one counts only when an admin has approved it. */
    public Optional<Account> approved(UUID ownerId) {
        return jdbc.sql("SELECT id, bank_code, account_last4 FROM owner_bank_accounts WHERE owner_id = ? AND status = 'VERIFIED'").param(ownerId)
                .query((row, n) -> new Account(row.getObject("id", UUID.class), bank(row.getString("bank_code")), row.getString("account_last4"))).optional();
    }

    public Map<UUID, Full> forTransfer(Collection<UUID> accountIds) {
        return accountIds.isEmpty() ? Map.of() : jdbc.sql("SELECT * FROM owner_bank_accounts WHERE id IN (:ids)").param("ids", accountIds)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), new Full(
                        row.getString("bank_code"), bank(row.getString("bank_code")), row.getString("branch_code"), row.getString("branch_name"),
                        row.getString("holder_name"), box.openText(row.getString("account_number_encrypted")))))
                .list().stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    public static String bank(String code) {
        return Banks.NAMES.getOrDefault(code, "?");
    }
}
