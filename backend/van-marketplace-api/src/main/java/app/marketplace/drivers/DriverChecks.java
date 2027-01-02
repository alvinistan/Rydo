package app.marketplace.drivers;

import app.marketplace.common.CheckOutcome;
import app.marketplace.common.Checks;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.files.DocumentView;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.DriverDto.Decision;
import app.marketplace.drivers.DriverDto.DecisionInput;
import app.marketplace.drivers.DriverDto.Detail;
import app.marketplace.drivers.DriverDto.Summary;
import app.marketplace.owners.Owners;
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

/** What admins do with drivers. */
@Service
@Transactional
public class DriverChecks {

    /** A first check, or new papers of a driver who is approved already. */
    private static final String WAITS = """
            (d.verification_status = 'PENDING' OR (d.verification_status = 'VERIFIED' AND d.account_status <> 'INACTIVE'
              AND EXISTS (SELECT 1 FROM driver_documents p WHERE p.driver_id = d.id AND p.status = 'PENDING')))
            """;

    private final JdbcClient jdbc;
    private final Drivers drivers;
    private final DriverProfiles profiles;
    private final Owners owners;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    DriverChecks(JdbcClient jdbc, Drivers drivers, DriverProfiles profiles, Owners owners, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.drivers = drivers;
        this.profiles = profiles;
        this.owners = owners;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public Waiting waiting() {
        return jdbc.sql("SELECT count(*), min(submitted_at) FROM drivers d WHERE " + WAITS)
                .query((row, n) -> new Waiting(row.getInt(1), instant(row, "min"))).single();
    }

    @Transactional(readOnly = true)
    List<Summary> list() {
        record Row(Drivers.Driver driver, boolean waits, Instant submittedAt) {}
        var rows = jdbc.sql("SELECT x.* FROM (" + Drivers.SELECT.replace("d.*,", "d.*, " + WAITS + " AS waits,")
                        + ") x WHERE x.verification_status <> 'DRAFT' ORDER BY NOT x.waits, x.submitted_at LIMIT 500")
                .query((row, n) -> new Row(Drivers.driver(row, n), row.getBoolean("waits"), instant(row, "submitted_at"))).list();
        var names = owners.names(rows.stream().map(row -> row.driver.ownerId()).distinct().toList());
        return rows.stream().map(row -> new Summary(
                row.driver.id(), row.driver.fullName(), names.get(row.driver.ownerId()), row.driver.verificationStatus(), row.driver.state(),
                row.driver.licenceExpiresOn(), row.waits && row.driver.verificationStatus().equals("VERIFIED"), row.submittedAt, row.driver.ownerId())).toList();
    }

    Detail detail(UUID id) {
        var driver = driver(id);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "VIEW", "DRIVER", id, null, null));
        var documents = profiles.documents().of(id);
        return jdbc.sql("SELECT licence_number, licence_class, submitted_at FROM drivers WHERE id = ?").param(id).query((row, n) -> new Detail(
                id, driver.ownerId(), owners.find(driver.ownerId()).orElseThrow().displayName(), driver.fullName(), driver.phone(),
                row.getString("licence_number"), row.getString("licence_class"), driver.licenceExpiresOn(), driver.verificationStatus(),
                driver.state(), driver.verificationStatus().equals("VERIFIED") && waits(documents), instant(row, "submitted_at"), documents,
                profiles.history(id))).single();
    }

    @Transactional(readOnly = true)
    ResponseEntity<byte[]> openDocument(UUID driverId, UUID documentId) {
        return profiles.documents().open(driverId, documentId);
    }

    Detail decide(UUID id, DecisionInput input) {
        jdbc.sql("SELECT 1 FROM drivers WHERE id = ? FOR UPDATE").param(id).query(Integer.class).optional();
        var driver = driver(id);
        owners.refuseOwnCheck(driver.ownerId(), CurrentUser.id());
        if (CurrentUser.id().equals(driver.userId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "OWN_CHECK", "Another admin must check your own papers.");
        }
        if (input.decision() != Decision.APPROVE && input.decision() != Decision.RESTORE) {
            Checks.requireMessage(input.message());
        }
        Checks.requirePossible(driver.state() != DriverState.INACTIVE);
        var accepted = input.acceptedDocuments() == null ? List.<UUID>of() : input.acceptedDocuments();
        var refused = input.refusedDocuments() == null ? List.<UUID>of() : input.refusedDocuments();
        var from = driver.verificationStatus();
        var renewal = from.equals("VERIFIED") && waits(profiles.documents().of(id));
        String to;
        switch (input.decision()) {
            case APPROVE -> {
                Checks.requirePossible((from.equals("PENDING") || renewal) && refused.isEmpty());
                profiles.documents().requireSeen(id, accepted);
                if (input.licenceClass() == null || input.licenceClass().isBlank() || input.licenceExpiresOn() == null) {
                    throw new ApiException(
                            HttpStatus.UNPROCESSABLE_CONTENT, "LICENCE_DETAILS_NEEDED", "Enter the classes and the end date that you see on the licence.");
                }
                profiles.documents().decide(id, refused, accepted);
                if (!profiles.documents().valid(id, drivers.today()).containsAll(DriverProfiles.NEEDED)) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DOCUMENTS_MISSING", "A needed paper is missing or has ended.");
                }
                jdbc.sql("UPDATE drivers SET verification_status = 'VERIFIED', licence_class = ?, licence_expires_on = ?, updated_at = now() WHERE id = ?")
                        .params(input.licenceClass().trim(), input.licenceExpiresOn(), id).update();
                to = "VERIFIED";
            }
            case MORE_INFO, REJECT -> {
                Checks.requirePossible(from.equals("PENDING") || renewal);
                // An approved driver stays approved with the old papers when the new ones are refused.
                to = renewal ? "VERIFIED" : input.decision() == Decision.REJECT ? "REJECTED" : "MORE_INFO";
                profiles.documents().decide(id, renewal && refused.isEmpty() ? waiting(id) : refused, List.of());
                jdbc.sql("UPDATE drivers SET verification_status = ?, updated_at = now() WHERE id = ?").params(to, id).update();
            }
            case SUSPEND, RESTORE -> {
                var suspend = input.decision() == Decision.SUSPEND;
                Checks.requirePossible(suspend != (driver.state() == DriverState.SUSPENDED));
                jdbc.sql("UPDATE drivers SET account_status = ?, updated_at = now() WHERE id = ?").params(suspend ? "SUSPENDED" : "ACTIVE", id).update();
                to = suspend ? "SUSPENDED" : from;
                from = suspend ? from : "SUSPENDED";
            }
            default -> throw new IllegalStateException();
        }
        profiles.history(id, from, to, input.message(), CurrentUser.id());
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", input.decision().name(), "DRIVER", id, Map.of("status", from), AuditRecorder.decided(to, input.message())));
        events.publishEvent(new DriverChecked(id, driver.ownerId(), driver.userId(), driver.fullName(), CheckOutcome.of(input.decision()), input.message()));
        return detail(id);
    }

    private List<UUID> waiting(UUID id) {
        return profiles.documents().of(id).stream().filter(d -> d.status() == DocumentView.Status.PENDING).map(DocumentView::id).toList();
    }

    private static boolean waits(List<DocumentView> documents) {
        return documents.stream().anyMatch(document -> document.status() == DocumentView.Status.PENDING);
    }

    private Drivers.Driver driver(UUID id) {
        return drivers.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "DRIVER_NOT_FOUND", "There is no such driver."));
    }

    private static Instant instant(ResultSet row, String column) throws SQLException {
        var time = row.getObject(column, OffsetDateTime.class);
        return time == null ? null : time.toInstant();
    }
}
