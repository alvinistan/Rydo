package app.marketplace.owners;

import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.Checks.Status;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.files.Documents;
import app.marketplace.common.files.PrivateFiles;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.RoleGrants;
import app.marketplace.common.security.SecretBox;
import app.marketplace.users.Accounts;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/** What a person does for their own company: details, papers, bank account, and sending all of it for a check. */
@Service
@Transactional
class OwnerRegistration {

    @Schema(name = "CompanyType")
    enum Type { INDIVIDUAL, BUSINESS }

    @Schema(name = "CompanyDocumentType")
    enum DocumentType { IDENTITY_FRONT, IDENTITY_BACK, BUSINESS_REGISTRATION, ADDRESS_PROOF, BANK_PROOF, OTHER }

    @Schema(name = "CompanyInput")
    record Input(
            @NotNull Type type,
            @Schema(description = "As on the identity card") @NotBlank @Size(max = 100) String fullName,
            @Schema(description = "Shown to passengers. Without it, the full name is shown") @Size(max = 100) String businessName,
            @Size(max = 50) String businessRegistrationNumber,
            @Schema(example = "199012345678") @NotNull @Pattern(regexp = "[0-9]{9}[VX]|[0-9]{12}") String identityNumber,
            @Schema(description = "Needed unless carSharingOnly") @Size(max = 300) String address,
            @Schema(description = "Needed unless carSharingOnly") @Size(max = 100) String town,
            @Schema(description = "A private person who only shares a car. No address and no proof of it are needed, and no van trips are possible")
            Boolean carSharingOnly) {

        boolean onlyCarSharing() {
            return Boolean.TRUE.equals(carSharingOnly);
        }
    }

    @Schema(name = "CompanyContactInput")
    record ContactInput(
            @Schema(example = "+94771234567") @NotNull @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone, @NotBlank @Size(max = 100) String town) {}

    @Schema(name = "BankAccountInput")
    record BankInput(
            @NotNull @Pattern(regexp = "[0-9]{4}") String bankCode,
            @Schema(description = "Three digits, printed in the bank book") @NotNull @Pattern(regexp = "[0-9]{3}") String branchCode,
            @NotBlank @Size(max = 100) String branchName, @NotNull @Pattern(regexp = "[0-9]{5,20}") String accountNumber,
            @NotBlank @Size(max = 100) String holderName) {}

    @Schema(name = "BankAccountStatus")
    enum BankStatus { PENDING, VERIFIED, REJECTED, REPLACED }

    @Schema(name = "BankAccount")
    record BankView(
            @NotNull UUID id, @NotNull String bankCode, @NotNull String bankName, @NotNull String branchCode, @NotNull String branchName,
            @NotNull String holderName, @NotNull String lastDigits, @NotNull BankStatus status, String reason, @NotNull Instant sentAt) {}

    @Schema(name = "Company")
    record View(
            @NotNull UUID id, @NotNull Type type, @NotNull String displayName, @NotNull String fullName, String businessName,
            String businessRegistrationNumber, String address, String town, @NotNull String phone, @NotNull Boolean carSharingOnly,
            @Schema(allowableValues = {"DRAFT", "PENDING", "MORE_INFO", "VERIFIED", "REJECTED", "SUSPENDED"}) @NotNull String status,
            @Schema(description = "What the last check said") String message,
            @NotNull List<DocumentView> documents, @Schema(description = "Papers that are still needed") @NotNull Set<String> missing,
            @Schema(description = "The newest first, without old ones") @NotNull List<BankView> bankAccounts) {}

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Accounts accounts;
    private final RoleGrants roles;
    private final SecretBox box;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final Documents documents;

    OwnerRegistration(
            JdbcClient jdbc, Owners owners, Accounts accounts, RoleGrants roles, SecretBox box, AuditRecorder audit,
            ApplicationEventPublisher events, PrivateFiles files, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.accounts = accounts;
        this.roles = roles;
        this.box = box;
        this.audit = audit;
        this.events = events;
        this.documents = new Documents(jdbc, files, properties.timeZone(), "owner_documents", "owner_id");
    }

    View register(Input input) {
        checkDetails(input);
        var userId = CurrentUser.id();
        var phone = accounts.find(userId).orElseThrow().phone();
        if (phone == null) {
            throw invalid("PHONE_NEEDED", "Log in with your mobile number to register a company.");
        }
        var id = jdbc.sql("""
                INSERT INTO owners (user_id, owner_type, display_name, legal_name, business_registration_no, identity_number_encrypted,
                                    contact_phone, address, town, car_sharing_only)
                VALUES (:user, :type, :display, :legal, :business, :identity, :phone, :address, :town, :carOnly)
                ON CONFLICT (user_id) DO NOTHING RETURNING id
                """)
                .params(values(input)).param("user", userId).param("phone", phone).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "COMPANY_EXISTS", "You have a company account already."));
        roles.grant(userId, "OWNER");
        log(id, "REGISTER", null);
        return view(owners.current());
    }

    View update(Input input) {
        checkDetails(input);
        var owner = owners.currentForChange();
        // An approved car owner can add what is needed for vans. That is checked like a new registration.
        var forVans = owner.carSharingOnly() && owner.isVerified() && !input.onlyCarSharing();
        if (!forVans) {
            requireOpen(owner);
        }
        jdbc.sql("""
                UPDATE owners SET owner_type = :type, display_name = :display, legal_name = :legal, business_registration_no = :business,
                  identity_number_encrypted = :identity, address = :address, town = :town, car_sharing_only = :carOnly,
                  verification_status = :status, updated_at = now() WHERE id = :id
                """).params(values(input)).param("id", owner.id()).param("status", forVans ? "DRAFT" : owner.status()).update();
        if (forVans) {
            history(owner.id(), owner.status(), "DRAFT", null, null);
        }
        log(owner.id(), "UPDATE", null);
        return view(owner(owner.id()));
    }

    View contact(ContactInput input) {
        var owner = owners.currentForChange();
        jdbc.sql("UPDATE owners SET contact_phone = ?, town = ?, updated_at = now() WHERE id = ?").params(input.phone(), input.town().trim(), owner.id()).update();
        log(owner.id(), "UPDATE", null);
        return view(owner(owner.id()));
    }

    private Map<String, Object> values(Input input) {
        var values = new java.util.HashMap<String, Object>();
        var business = input.type() == Type.BUSINESS;
        values.put("type", input.type().name());
        values.put("display", business ? input.businessName().trim() : input.fullName().trim());
        values.put("legal", input.fullName().trim());
        values.put("business", business ? input.businessRegistrationNumber().trim() : null);
        values.put("identity", box.sealText(input.identityNumber()));
        values.put("address", blank(input.address()) ? null : input.address().trim());
        values.put("town", blank(input.town()) ? null : input.town().trim());
        values.put("carOnly", input.onlyCarSharing());
        return values;
    }

    private static void checkDetails(Input input) {
        if (input.type() == Type.BUSINESS && (blank(input.businessName()) || blank(input.businessRegistrationNumber()))) {
            throw invalid("BUSINESS_DETAILS_NEEDED", "Enter the name and the registration number of the business.");
        }
        if (input.onlyCarSharing() ? input.type() == Type.BUSINESS : blank(input.address()) || blank(input.town())) {
            throw invalid("ADDRESS_NEEDED", "Enter the address and the town.");
        }
    }

    @Transactional(readOnly = true)
    View mine() {
        return view(owners.current());
    }

    DocumentView addDocument(DocumentType type, MultipartFile file) {
        var owner = owners.currentForChange();
        // A bank account can change at any time. Other papers are fixed while they are checked and afterwards.
        if (type != DocumentType.BANK_PROOF) {
            requireOpen(owner);
        }
        return documents.add(owner.id(), type.name(), file, null, CurrentUser.id());
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openDocument(UUID id) {
        return documents.open(owners.current().id(), id);
    }

    View submit() {
        var owner = owners.currentForChange();
        requireOpen(owner);
        var missing = documents.missing(owner.id(), needed(owner.id()));
        if (!missing.isEmpty()) {
            throw invalid("DOCUMENTS_MISSING", "Still needed: " + String.join(", ", missing));
        }
        jdbc.sql("UPDATE owners SET verification_status = 'PENDING', submitted_at = now(), updated_at = now() WHERE id = ?")
                .param(owner.id()).update();
        history(owner.id(), owner.status(), "PENDING", null, null);
        log(owner.id(), "SUBMIT", null);
        return view(owner(owner.id()));
    }

    /** New details never replace the account in use. That happens only when they are approved. */
    View addBankAccount(BankInput input) {
        var owner = owners.currentForChange();
        if (!Banks.NAMES.containsKey(input.bankCode())) {
            throw invalid("BANK_UNKNOWN", "Choose a bank from the list.");
        }
        var proof = documents.of(owner.id()).stream().filter(d -> d.type().equals("BANK_PROOF") && d.status() == DocumentView.Status.PENDING)
                .findFirst().orElseThrow(() -> invalid("BANK_PROOF_MISSING", "Send a photo of the bank book or statement first."));
        // Two quick clicks take turns here.
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR UPDATE").param(owner.id()).query(Integer.class).single();
        if (jdbc.sql("SELECT EXISTS (SELECT 1 FROM owner_bank_accounts WHERE owner_id = ? AND status = 'PENDING')").param(owner.id())
                .query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.CONFLICT, "BANK_ACCOUNT_WAITING", "We are checking your last bank account. Please wait.");
        }
        var last = input.accountNumber().substring(input.accountNumber().length() - 4);
        var id = jdbc.sql("""
                INSERT INTO owner_bank_accounts (owner_id, bank_code, branch_code, branch_name, holder_name, account_number_encrypted,
                                                 account_last4, account_fingerprint, proof_storage_key)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING id
                """)
                .params(owner.id(), input.bankCode(), input.branchCode(), input.branchName().trim(), input.holderName().trim(),
                        box.sealText(input.accountNumber()), last, box.fingerprint(input.bankCode() + input.accountNumber()),
                        documents.key(owner.id(), proof.id()))
                .query(UUID.class).single();
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", "CREATE", "BANK_ACCOUNT", id, null, Map.of("endsWith", last)));
        events.publishEvent(new BankAccountSent(owner.userId(), last));
        return view(owner(owner.id()));
    }

    private View view(Owners.Owner owner) {
        var accounts = bankAccounts(jdbc, owner.id());
        return jdbc.sql("SELECT * FROM owners WHERE id = ?").param(owner.id()).query((row, n) -> new View(
                owner.id(), Type.valueOf(row.getString("owner_type")), owner.displayName(), row.getString("legal_name"),
                row.getString("owner_type").equals("BUSINESS") ? owner.displayName() : null, row.getString("business_registration_no"),
                row.getString("address"), row.getString("town"), row.getString("contact_phone"), owner.carSharingOnly(), owner.status(), lastMessage(owner),
                documents.of(owner.id()), documents.missing(owner.id(), needed(owner.id())), accounts)).single();
    }

    static List<BankView> bankAccounts(JdbcClient jdbc, UUID ownerId) {
        return jdbc.sql("SELECT * FROM owner_bank_accounts WHERE owner_id = ? AND status <> 'REPLACED' ORDER BY created_at DESC").param(ownerId)
                .query((row, n) -> new BankView(
                        row.getObject("id", UUID.class), row.getString("bank_code"), Banks.NAMES.getOrDefault(row.getString("bank_code"), "?"),
                        row.getString("branch_code"), row.getString("branch_name"), row.getString("holder_name"), row.getString("account_last4"),
                        BankStatus.valueOf(row.getString("status")), row.getString("reason"),
                        row.getObject("created_at", OffsetDateTime.class).toInstant()))
                .list();
    }

    private String lastMessage(Owners.Owner owner) {
        if (Set.of("DRAFT", "PENDING", "VERIFIED").contains(owner.status())) {
            return null;
        }
        return jdbc.sql("SELECT coalesce(reason, '') FROM owner_verification_history WHERE owner_id = ? ORDER BY created_at DESC LIMIT 1")
                .param(owner.id()).query(String.class).optional().orElse(null);
    }

    List<String> needed(UUID id) {
        var needed = new ArrayList<>(List.of("IDENTITY_FRONT", "IDENTITY_BACK"));
        if (owners.find(id).orElseThrow().carSharingOnly()) {
            return needed;
        }
        needed.add("ADDRESS_PROOF");
        if (jdbc.sql("SELECT owner_type FROM owners WHERE id = ?").param(id).query(String.class).single().equals("BUSINESS")) {
            needed.add("BUSINESS_REGISTRATION");
        }
        return needed;
    }

    void history(UUID id, String from, String to, String reason, UUID admin) {
        jdbc.sql("INSERT INTO owner_verification_history (owner_id, from_status, to_status, reason, decided_by) VALUES (?, ?, ?, ?, ?)")
                .params(id, from, to, reason, admin).update();
    }

    List<HistoryEntry> history(UUID id) {
        return jdbc.sql("""
                SELECT h.from_status, h.to_status, h.reason, coalesce(u.full_name, u.email) AS name, h.created_at
                FROM owner_verification_history h LEFT JOIN users u ON u.id = h.decided_by WHERE h.owner_id = ? ORDER BY h.created_at DESC
                """).param(id).query((row, n) -> new HistoryEntry(
                        row.getString("from_status"), row.getString("to_status"), row.getString("reason"), row.getString("name"),
                        row.getObject("created_at", OffsetDateTime.class).toInstant())).list();
    }

    private Owners.Owner owner(UUID id) {
        return owners.find(id).orElseThrow();
    }

    private static void requireOpen(Owners.Owner owner) {
        if (!Status.valueOf(owner.status()).isOpen()) {
            throw new ApiException(HttpStatus.CONFLICT, "COMPANY_LOCKED", "These details are being checked or are approved. Contact support to change them.");
        }
    }

    private void log(UUID id, String action, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "OWNER", id, null, after));
    }

    private static boolean blank(String text) {
        return text == null || text.isBlank();
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    /** A method, because Spring puts a proxy in front of this class and its fields are empty. */
    Documents documents() {
        return documents;
    }
}
