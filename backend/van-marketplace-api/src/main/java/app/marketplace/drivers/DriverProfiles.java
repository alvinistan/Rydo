package app.marketplace.drivers;

import app.marketplace.common.Checks.HistoryEntry;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.files.Documents;
import app.marketplace.common.files.PrivateFiles;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.RoleGrants;
import app.marketplace.drivers.DriverDto.DocumentType;
import app.marketplace.drivers.DriverDto.Profile;
import app.marketplace.drivers.DriverDto.ProfileInput;
import app.marketplace.owners.Owners;
import app.marketplace.users.Accounts;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/** What drivers do for themselves. The company only named their number; the papers come from the person. */
@Service
@Transactional
class DriverProfiles {

    static final List<String> NEEDED = List.of("LICENCE_FRONT", "LICENCE_BACK", "PHOTO");

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final Owners owners;
    private final CompanyDrivers company;
    private final RoleGrants roles;
    private final AuditRecorder audit;
    private final Documents documents;

    DriverProfiles(
            JdbcClient jdbc, Accounts accounts, Owners owners, CompanyDrivers company, RoleGrants roles, AuditRecorder audit,
            PrivateFiles files, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.owners = owners;
        this.company = company;
        this.roles = roles;
        this.audit = audit;
        this.documents = new Documents(jdbc, files, properties.timeZone(), "driver_documents", "driver_id");
    }

    @Transactional(readOnly = true)
    Profile get() {
        return view(mine());
    }

    /** The first save joins the company: the number was proved by the SMS code at login. */
    Profile save(ProfileInput input) {
        var driver = mineForChange();
        requireOpen(driver);
        try {
            jdbc.sql("UPDATE drivers SET user_id = ?, full_name = ?, licence_number = ?, updated_at = now() WHERE id = ?")
                    .params(CurrentUser.id(), input.fullName().trim(), input.licenceNumber(), driver.id()).update();
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "LICENCE_IN_USE", "Another driver uses this licence number. Please check it.");
        }
        roles.grant(CurrentUser.id(), "DRIVER");
        log(driver.id(), driver.userId() == null ? "JOIN" : "UPDATE");
        return get();
    }

    DocumentView addDocument(DocumentType type, MultipartFile file, LocalDate expiresOn) {
        var driver = joined();
        // An approved driver may send a new licence. The old one counts until the new one is approved.
        if (driver.verificationStatus().equals("PENDING")) {
            requireOpen(driver);
        }
        if (type == DocumentType.LICENCE_FRONT && expiresOn == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "EXPIRY_NEEDED", "Enter the date on which the licence ends.");
        }
        var document = documents.add(driver.id(), type.name(), file, expiresOn, CurrentUser.id());
        if (driver.verificationStatus().equals("VERIFIED")) {
            jdbc.sql("UPDATE drivers SET submitted_at = now() WHERE id = ?").param(driver.id()).update();
        }
        return document;
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openDocument(UUID id) {
        return documents.open(mine().id(), id);
    }

    Profile submit() {
        var driver = joined();
        requireOpen(driver);
        var missing = documents.missing(driver.id(), NEEDED);
        if (!missing.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DOCUMENTS_MISSING", "Still needed: " + String.join(", ", missing));
        }
        var ends = documents.of(driver.id()).stream().filter(d -> d.type().equals("LICENCE_FRONT")).findFirst().orElseThrow().expiresOn();
        jdbc.sql("UPDATE drivers SET verification_status = 'PENDING', licence_expires_on = ?, submitted_at = now(), updated_at = now() WHERE id = ?")
                .params(ends, driver.id()).update();
        history(driver.id(), driver.verificationStatus(), "PENDING", null, null);
        log(driver.id(), "SUBMIT");
        return get();
    }

    /** Found by the account, or before joining by the number that the company named. */
    private Drivers.Driver mine() {
        var userId = CurrentUser.id();
        var phone = accounts.find(userId).orElseThrow().phone();
        return jdbc.sql(Drivers.SELECT + """
                WHERE d.account_status <> 'INACTIVE' AND (d.user_id = :user OR (d.user_id IS NULL AND d.phone = :phone))
                ORDER BY d.user_id IS NULL LIMIT 1
                """).param("user", userId).param("phone", phone, java.sql.Types.VARCHAR).query(Drivers::driver).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOT_A_DRIVER", "No company has added this number as a driver."));
    }

    private Drivers.Driver mineForChange() {
        var driver = mine();
        if (driver.state() == DriverState.SUSPENDED) {
            throw new ApiException(HttpStatus.FORBIDDEN, "DRIVER_SUSPENDED", "This driver is suspended. Please contact support.");
        }
        return driver;
    }

    private Drivers.Driver joined() {
        var driver = mineForChange();
        if (driver.userId() == null) {
            throw new ApiException(HttpStatus.CONFLICT, "JOIN_FIRST", "Send your name and licence number first.");
        }
        return driver;
    }

    private static void requireOpen(Drivers.Driver driver) {
        if (Set.of("PENDING", "VERIFIED").contains(driver.verificationStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "DRIVER_LOCKED", "These details are being checked or are approved. Contact support to change them.");
        }
    }

    private Profile view(Drivers.Driver driver) {
        var history = history(driver.id());
        var refused = Set.of("MORE_INFO", "REJECTED").contains(driver.verificationStatus()) || driver.state() == DriverState.SUSPENDED;
        return jdbc.sql("SELECT licence_number, licence_class FROM drivers WHERE id = ?").param(driver.id()).query((row, n) -> new Profile(
                driver.id(), owners.find(driver.ownerId()).orElseThrow().displayName(), driver.userId() != null, driver.fullName(), driver.phone(),
                row.getString("licence_number"), row.getString("licence_class"), driver.licenceExpiresOn(), driver.verificationStatus(),
                driver.state(), refused && !history.isEmpty() ? history.getFirst().reason() : null, documents.of(driver.id()),
                documents.missing(driver.id(), NEEDED), company.leave(driver.id()))).single();
    }

    void history(UUID id, String from, String to, String reason, UUID admin) {
        jdbc.sql("INSERT INTO driver_verification_history (driver_id, from_status, to_status, reason, decided_by) VALUES (?, ?, ?, ?, ?)")
                .params(id, from, to, reason, admin).update();
    }

    List<HistoryEntry> history(UUID id) {
        return jdbc.sql("""
                SELECT h.from_status, h.to_status, h.reason, coalesce(u.full_name, u.email) AS name, h.created_at
                FROM driver_verification_history h LEFT JOIN users u ON u.id = h.decided_by WHERE h.driver_id = ? ORDER BY h.created_at DESC
                """).param(id).query((row, n) -> new HistoryEntry(
                        row.getString("from_status"), row.getString("to_status"), row.getString("reason"), row.getString("name"),
                        row.getObject("created_at", OffsetDateTime.class).toInstant())).list();
    }

    private void log(UUID id, String action) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "DRIVER", action, "DRIVER", id, null, null));
    }

    /** A method, because Spring puts a proxy in front of this class and its fields are empty. */
    Documents documents() {
        return documents;
    }
}
