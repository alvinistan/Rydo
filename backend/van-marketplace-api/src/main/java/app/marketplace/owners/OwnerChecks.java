package app.marketplace.owners;

import app.marketplace.common.CheckOutcome;
import app.marketplace.common.Checks;
import app.marketplace.common.Checks.Decision;
import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.files.Documents;
import app.marketplace.common.files.PrivateFiles;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.SecretBox;
import app.marketplace.owners.OwnerRegistration.BankView;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What admins do with companies and their bank accounts. */
@Service
@Transactional
public class OwnerChecks {

    @Schema(name = "CompanySummary")
    record Summary(
            @NotNull UUID id, @NotNull String displayName, @NotNull String type, String town, @NotNull String phone, @NotNull String status,
            Instant submittedAt) {}

    @Schema(name = "CompanyCheck")
    record Detail(
            @NotNull UUID id, @NotNull String type, @NotNull String displayName, @NotNull String fullName, @NotNull String identityNumber,
            String businessRegistrationNumber, String address, String town, @NotNull String phone, @NotNull Boolean carSharingOnly, @NotNull String status,
            Instant submittedAt, @NotNull List<DocumentView> documents, @NotNull List<BankView> bankAccounts,
            @NotNull List<HistoryEntry> history) {}

    @Schema(name = "CompanyDecision")
    enum CompanyDecision { APPROVE, MORE_INFO, REJECT, SUSPEND, RESTORE }

    @Schema(name = "CompanyDecisionInput")
    record DecisionInput(
            @NotNull CompanyDecision decision, @Schema(description = "Sent to the company. Needed for all but APPROVE and RESTORE") @Size(max = 500) String message,
            @Schema(description = "Papers that must be sent again") List<@NotNull UUID> refusedDocuments) {}

    @Schema(name = "BankAccountSummary")
    record BankSummary(
            @NotNull UUID id, @NotNull String company, @NotNull String bankName, @NotNull String lastDigits, @NotNull String status,
            @NotNull Instant sentAt) {}

    @Schema(name = "BankAccountCheck")
    record BankDetail(
            @NotNull UUID id, @NotNull UUID companyId, @NotNull String company, @NotNull String fullName, @NotNull String bankName,
            @NotNull String branchCode, @NotNull String branchName, @NotNull String holderName, @NotNull String accountNumber,
            @Schema(description = "Other companies with the same account") @NotNull List<String> alsoUsedBy, @NotNull String status,
            String reason, @NotNull Instant sentAt) {}

    @Schema(name = "BankAccountDecisionInput")
    record BankDecisionInput(@NotNull Boolean approved, @Schema(description = "Needed when it is not approved") @Size(max = 500) String message) {}

    private final JdbcClient jdbc;
    private final Owners owners;
    private final OwnerRegistration registration;
    private final SecretBox box;
    private final PrivateFiles files;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    OwnerChecks(JdbcClient jdbc, Owners owners, OwnerRegistration registration, SecretBox box, PrivateFiles files, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.registration = registration;
        this.box = box;
        this.files = files;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public Waiting waitingCompanies() {
        return waiting("SELECT count(*), min(submitted_at) FROM owners WHERE verification_status = 'PENDING'");
    }

    @Transactional(readOnly = true)
    public Waiting waitingBankAccounts() {
        return waiting("SELECT count(*), min(created_at) FROM owner_bank_accounts WHERE status = 'PENDING'");
    }

    private Waiting waiting(String sql) {
        return jdbc.sql(sql).query((row, n) -> new Waiting(row.getInt(1), instant(row, "min"))).single();
    }

    /** Those that wait come first, the oldest at the top. */
    @Transactional(readOnly = true)
    List<Summary> list(String status) {
        return jdbc.sql("""
                SELECT * FROM owners WHERE (CAST(:status AS text) IS NULL AND verification_status <> 'DRAFT') OR verification_status = :status
                ORDER BY verification_status <> 'PENDING', submitted_at, created_at LIMIT 500
                """).param("status", status, java.sql.Types.VARCHAR)
                .query((row, n) -> new Summary(
                        row.getObject("id", UUID.class), row.getString("display_name"), row.getString("owner_type"), row.getString("town"),
                        row.getString("contact_phone"), row.getString("verification_status"), instant(row, "submitted_at"))).list();
    }

    Detail detail(UUID id) {
        owner(id);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "VIEW", "OWNER", id, null, null));
        return jdbc.sql("SELECT * FROM owners WHERE id = ?").param(id).query((row, n) -> new Detail(
                id, row.getString("owner_type"), row.getString("display_name"), row.getString("legal_name"),
                box.openText(row.getString("identity_number_encrypted")), row.getString("business_registration_no"), row.getString("address"),
                row.getString("town"), row.getString("contact_phone"), row.getBoolean("car_sharing_only"), row.getString("verification_status"),
                instant(row, "submitted_at"), registration.documents().of(id), OwnerRegistration.bankAccounts(jdbc, id), registration.history(id))).single();
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openDocument(UUID ownerId, UUID documentId) {
        return registration.documents().open(ownerId, documentId);
    }

    Detail decide(UUID id, DecisionInput input) {
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR UPDATE").param(id).query(Integer.class).optional();
        var owner = owner(id);
        owners.refuseOwnCheck(id, CurrentUser.id());
        var decision = input.decision();
        if (decision != CompanyDecision.APPROVE && decision != CompanyDecision.RESTORE) {
            Checks.requireMessage(input.message());
        }
        var refused = input.refusedDocuments() == null ? List.<UUID>of() : input.refusedDocuments();
        var from = owner.status();
        var to = switch (decision) {
            case APPROVE -> {
                Checks.requirePossible(from.equals("PENDING") && refused.isEmpty());
                if (!registration.documents().missing(id, registration.needed(id)).isEmpty()) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DOCUMENTS_MISSING", "A needed paper is missing or has ended.");
                }
                yield "VERIFIED";
            }
            case MORE_INFO -> {
                Checks.requirePossible(from.equals("PENDING"));
                yield "MORE_INFO";
            }
            case REJECT -> {
                Checks.requirePossible(from.equals("PENDING"));
                yield "REJECTED";
            }
            case SUSPEND -> {
                Checks.requirePossible(from.equals("VERIFIED"));
                yield "SUSPENDED";
            }
            case RESTORE -> {
                Checks.requirePossible(from.equals("SUSPENDED"));
                yield "VERIFIED";
            }
        };
        // A bank book is checked with its bank account, never here. No other paper can change while the company waits.
        var accepted = registration.documents().of(id).stream()
                .filter(document -> decision == CompanyDecision.APPROVE && !document.type().equals("BANK_PROOF")).map(DocumentView::id).toList();
        registration.documents().decide(id, refused, accepted);
        jdbc.sql("UPDATE owners SET verification_status = ?, updated_at = now() WHERE id = ?").params(to, id).update();
        registration.history(id, from, to, input.message(), CurrentUser.id());
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", decision.name(), "OWNER", id, Map.of("status", from), AuditRecorder.decided(to, input.message())));
        events.publishEvent(new OwnerChecked(id, CheckOutcome.of(decision), null, input.message()));
        return detail(id);
    }

    @Transactional(readOnly = true)
    List<BankSummary> bankAccounts() {
        return jdbc.sql("""
                SELECT a.*, o.display_name FROM owner_bank_accounts a JOIN owners o ON o.id = a.owner_id WHERE a.status <> 'REPLACED'
                ORDER BY a.status <> 'PENDING', a.created_at LIMIT 500
                """).query((row, n) -> new BankSummary(
                        row.getObject("id", UUID.class), row.getString("display_name"), Banks.NAMES.getOrDefault(row.getString("bank_code"), "?"),
                        row.getString("account_last4"), row.getString("status"), instant(row, "created_at"))).list();
    }

    BankDetail bankAccount(UUID id) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "VIEW", "BANK_ACCOUNT", id, null, null));
        return jdbc.sql("SELECT a.*, o.display_name, o.legal_name FROM owner_bank_accounts a JOIN owners o ON o.id = a.owner_id WHERE a.id = ?")
                .param(id).query((row, n) -> new BankDetail(
                        id, row.getObject("owner_id", UUID.class), row.getString("display_name"), row.getString("legal_name"),
                        Banks.NAMES.getOrDefault(row.getString("bank_code"), "?"), row.getString("branch_code"), row.getString("branch_name"),
                        row.getString("holder_name"), box.openText(row.getString("account_number_encrypted")),
                        jdbc.sql("""
                                SELECT DISTINCT o.display_name FROM owner_bank_accounts a JOIN owners o ON o.id = a.owner_id
                                WHERE a.account_fingerprint = ? AND a.owner_id <> ? AND a.status IN ('PENDING','VERIFIED')
                                """).params(row.getString("account_fingerprint"), row.getObject("owner_id", UUID.class)).query(String.class).list(),
                        row.getString("status"), row.getString("reason"), instant(row, "created_at")))
                .optional().orElseThrow(OwnerChecks::noAccount);
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openBankProof(UUID id) {
        return Documents.answer(files.read(jdbc.sql("SELECT proof_storage_key FROM owner_bank_accounts WHERE id = ?").param(id)
                .query(String.class).optional().orElseThrow(OwnerChecks::noAccount)));
    }

    BankDetail decide(UUID id, BankDecisionInput input) {
        var ownerId = jdbc.sql("SELECT owner_id FROM owner_bank_accounts WHERE id = ? AND status = 'PENDING' FOR UPDATE").param(id)
                .query(UUID.class).optional().orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "ALREADY_DECIDED", "This was decided already."));
        owners.refuseOwnCheck(ownerId, CurrentUser.id());
        if (!input.approved()) {
            Checks.requireMessage(input.message());
        }
        if (input.approved()) {
            jdbc.sql("UPDATE owner_bank_accounts SET status = 'REPLACED' WHERE owner_id = ? AND status = 'VERIFIED'").param(ownerId).update();
        }
        jdbc.sql("""
                UPDATE owner_bank_accounts SET status = ?, verification_method = ?, verified_by = ?, decided_at = now(), reason = ? WHERE id = ?
                """).params(input.approved() ? "VERIFIED" : "REJECTED", input.approved() ? "DOCUMENT" : null, CurrentUser.id(), input.message(), id)
                .update();
        // The proof belongs to this one account. The next one needs its own.
        jdbc.sql("UPDATE owner_documents SET status = ? WHERE status = 'PENDING' AND storage_key = (SELECT proof_storage_key FROM owner_bank_accounts WHERE id = ?)")
                .params(input.approved() ? "ACCEPTED" : "REJECTED", id).update();
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", input.approved() ? Decision.APPROVE.name() : Decision.REJECT.name(), "BANK_ACCOUNT", id, null,
                AuditRecorder.decided(input.approved() ? "VERIFIED" : "REJECTED", input.message())));
        events.publishEvent(new OwnerChecked(
                ownerId, input.approved() ? CheckOutcome.APPROVED : CheckOutcome.REJECTED,
                jdbc.sql("SELECT account_last4 FROM owner_bank_accounts WHERE id = ?").param(id).query(String.class).single(), input.message()));
        return bankAccount(id);
    }

    private Owners.Owner owner(UUID id) {
        return owners.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "COMPANY_NOT_FOUND", "There is no such company."));
    }

    private static ApiException noAccount() {
        return new ApiException(HttpStatus.NOT_FOUND, "BANK_ACCOUNT_NOT_FOUND", "There is no such bank account.");
    }

    private static Instant instant(ResultSet row, String column) throws SQLException {
        var time = row.getObject(column, OffsetDateTime.class);
        return time == null ? null : time.toInstant();
    }
}
