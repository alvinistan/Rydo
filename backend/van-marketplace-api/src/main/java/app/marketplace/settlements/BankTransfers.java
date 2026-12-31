package app.marketplace.settlements;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.PayoutAccounts;
import app.marketplace.payments.Ledger;
import app.marketplace.settlements.PayoutDto.AdminView;
import app.marketplace.settlements.PayoutDto.FileView;
import app.marketplace.settlements.PayoutDto.PayoutService;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The transfers to companies and car owners. An admin gives them to the bank as a list, and records what the bank says. */
@Service
@Transactional
class BankTransfers {

    private record Transfer(UUID id, UUID settlementId, UUID ownerId, BigDecimal amount, String status) {}

    private record Item(UUID bankAccountId, BigDecimal amount, String reference) {}

    private static final String FILES = """
            SELECT f.id, f.created_at, f.transfer_count AS transfers, f.total_amount AS total,
              (SELECT count(*) FROM payouts WHERE file_id = f.id AND status = 'PAID') AS paid, (SELECT count(*) FROM payouts WHERE file_id = f.id AND status = 'RETURNED') AS returned
            FROM payout_files f\s""";

    private final JdbcClient jdbc;
    private final Payouts payouts;
    private final PayoutAccounts accounts;
    private final Ledger ledger;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    BankTransfers(JdbcClient jdbc, Payouts payouts, PayoutAccounts accounts, Ledger ledger, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.payouts = payouts;
        this.accounts = accounts;
        this.ledger = ledger;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    List<FileView> files(PayoutService service) {
        return jdbc.sql(FILES + "WHERE f.service = ? ORDER BY f.created_at DESC LIMIT 30").param(service.name()).query(FileView.class).list();
    }

    /** Everything of one service that is ready goes into one list. From then on it counts as sent, so no transfer is ever in two lists. */
    FileView create(PayoutService service) {
        var ready = jdbc.sql("""
                SELECT p.id, p.settlement_id, p.owner_id, p.amount, p.status FROM payouts p JOIN settlements s ON s.id = p.settlement_id
                WHERE p.status = 'CREATED' AND s.service = ? ORDER BY p.id FOR UPDATE OF p SKIP LOCKED
                """).param(service.name()).query(Transfer.class).list();
        // A hold that is placed at this moment either finds the transfer sent, or keeps it out of the list.
        var free = ready.stream().map(Transfer::ownerId).distinct().sorted().filter(owner -> !payouts.isHeld(service, owner)).collect(Collectors.toSet());
        ready.removeIf(transfer -> !free.contains(transfer.ownerId()));
        if (ready.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "NOTHING_TO_SEND", "No payout is ready to be sent.");
        }
        var total = ready.stream().map(Transfer::amount).reduce(BigDecimal.ZERO, BigDecimal::add);
        var id = jdbc.sql("INSERT INTO payout_files (service, transfer_count, total_amount, created_by) VALUES (?, ?, ?, ?) RETURNING id")
                .params(service.name(), ready.size(), total, CurrentUser.id()).query(UUID.class).single();
        jdbc.sql("UPDATE payouts SET status = 'SENT', sent_at = now(), file_id = :file WHERE id IN (:ids)").param("file", id)
                .param("ids", ready.stream().map(Transfer::id).toList()).update();
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "PAYOUT_FILE_CREATED", "PAYOUT_FILE", id, null, Map.of("service", service, "transfers", ready.size(), "total", total)));
        return jdbc.sql(FILES + "WHERE f.id = ?").param(id).query(FileView.class).single();
    }

    /** The whole account numbers are in it, so every look is recorded. The layout is a general one until the bank names its own. */
    byte[] download(UUID id) {
        var items = jdbc.sql("SELECT bank_account_id, amount, reference FROM payouts WHERE file_id = ? ORDER BY reference").param(id).query(Item.class).list();
        if (items.isEmpty()) {
            throw noFile();
        }
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "PAYOUT_FILE_OPENED", "PAYOUT_FILE", id, null, null));
        var to = accounts.forTransfer(items.stream().map(Item::bankAccountId).collect(Collectors.toSet()));
        return Stream.concat(
                        Stream.of("Reference,Bank code,Bank,Branch code,Branch,Account number,Account name,Amount LKR"),
                        items.stream().map(item -> {
                            var account = to.get(item.bankAccountId());
                            return Stream.of(
                                            item.reference(), account.bankCode(), account.bank(), account.branchCode(), account.branch(), account.number(), account.holder(),
                                            item.amount().toPlainString())
                                    .map(BankTransfers::cell).collect(Collectors.joining(","));
                        }))
                .collect(Collectors.joining("\r\n", "\uFEFF", "\r\n")).getBytes(StandardCharsets.UTF_8);
    }

    /** Names come from the owners, so none may act as a formula when the list is opened in a spreadsheet. */
    static String cell(String text) {
        var safe = !text.isEmpty() && "=+-@\t\r".indexOf(text.charAt(0)) >= 0 ? "'" + text : text;
        return safe.matches("[^\",\r\n]*") ? safe : "\"" + safe.replace("\"", "\"\"") + "\"";
    }

    AdminView paid(UUID transferId, String bankReference) {
        var transfer = lock(transferId);
        if (!transfer.status().equals("SENT")) {
            throw Payouts.wrongState();
        }
        pay(transfer, bankReference.strip());
        return payouts.one(transfer.settlementId());
    }

    /** The bank confirmed the whole list. Transfers that came back stay as they are. */
    FileView allPaid(UUID fileId, String bankReference) {
        var open = jdbc.sql("SELECT id FROM payouts WHERE file_id = ? AND status = 'SENT' ORDER BY id").param(fileId).query(UUID.class).list();
        if (open.isEmpty()) {
            throw Payouts.wrongState();
        }
        open.stream().map(this::lock).filter(transfer -> transfer.status().equals("SENT")).forEach(transfer -> pay(transfer, bankReference.strip()));
        return jdbc.sql(FILES + "WHERE f.id = ?").param(fileId).query(FileView.class).single();
    }

    private void pay(Transfer transfer, String bankReference) {
        jdbc.sql("UPDATE payouts SET status = 'PAID', bank_reference = ?, finished_at = now() WHERE id = ?").params(bankReference, transfer.id()).update();
        payouts.set(transfer.settlementId(), "APPROVED", "PAID", CurrentUser.id(), null);
        post("Paid to the owner", transfer, transfer.amount());
        record("PAYOUT_PAID", transfer, Map.of("bankReference", bankReference, "amount", transfer.amount()));
        events.publishEvent(new PayoutPaid(transfer.ownerId(), payouts.lock(transfer.settlementId()).service() == PayoutService.CAR_SHARING, transfer.amount(), jdbc.sql("""
                SELECT a.account_last4 FROM payouts p JOIN owner_bank_accounts a ON a.id = p.bank_account_id WHERE p.id = ?
                """).param(transfer.id()).query(String.class).single()));
    }

    /** Also possible after the bank had confirmed it, because banks send money back later too. */
    AdminView returned(UUID transferId, String reason) {
        var transfer = lock(transferId);
        if (!List.of("SENT", "PAID").contains(transfer.status())) {
            throw Payouts.wrongState();
        }
        if (transfer.status().equals("PAID")) {
            payouts.set(transfer.settlementId(), "PAID", "APPROVED", CurrentUser.id(), "The bank sent the money back");
            post("Sent back by the bank", transfer, transfer.amount().negate());
        }
        jdbc.sql("UPDATE payouts SET status = 'RETURNED', failure_reason = ?, finished_at = now() WHERE id = ?").params(reason.strip(), transfer.id()).update();
        record("PAYOUT_RETURNED", transfer, Map.of("reason", reason.strip(), "amount", transfer.amount()));
        return payouts.one(transfer.settlementId());
    }

    private void post(String text, Transfer transfer, BigDecimal amount) {
        ledger.postBank(text, List.of(
                new Ledger.Entry(Ledger.Account.OWNER_PAYABLE, transfer.ownerId(), amount), new Ledger.Entry(Ledger.Account.BANK, null, amount.negate())));
    }

    private void record(String action, Transfer transfer, Map<String, Object> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "PAYOUT", transfer.id(), Map.of("status", transfer.status()), after));
    }

    /** The statement first, as everywhere, then its transfer. */
    private Transfer lock(UUID id) {
        var settlement = jdbc.sql("SELECT settlement_id FROM payouts WHERE id = ?").param(id).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PAYOUT_NOT_FOUND", "There is no such payout."));
        payouts.lock(settlement);
        return jdbc.sql("SELECT id, settlement_id, owner_id, amount, status FROM payouts WHERE id = ? FOR UPDATE").param(id).query(Transfer.class).single();
    }

    private static ApiException noFile() {
        return new ApiException(HttpStatus.NOT_FOUND, "PAYOUT_FILE_NOT_FOUND", "There is no such list.");
    }
}
