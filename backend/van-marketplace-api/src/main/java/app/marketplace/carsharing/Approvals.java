package app.marketplace.carsharing;

import app.marketplace.carsharing.ApprovalDto.ApprovalInput;
import app.marketplace.carsharing.ApprovalDto.ApprovalView;
import app.marketplace.carsharing.ApprovalDto.OpeningView;
import app.marketplace.carsharing.ApprovalDto.Kind;
import app.marketplace.carsharing.ApprovalDto.State;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Decides whether Car Sharing is open. An admin opens it, which works only while a legal and an insurance approval
 * are both valid. When one of them ends, it closes by itself. The database function cs_open applies the same rule.
 */
@Service
@Transactional
class Approvals {

    private final ApprovalRepository approvals;
    private final JdbcClient jdbc;
    private final AuditRecorder audit;
    private final JsonMapper json;
    private final MarketplaceProperties properties;

    Approvals(
            ApprovalRepository approvals, JdbcClient jdbc, AuditRecorder audit, JsonMapper json, MarketplaceProperties properties) {
        this.approvals = approvals;
        this.jdbc = jdbc;
        this.audit = audit;
        this.json = json;
        this.properties = properties;
    }

    @Transactional(readOnly = true)
    public boolean isOpen() {
        return isApproved() && isSwitchedOn();
    }

    @Transactional(readOnly = true)
    public OpeningView everything() {
        var today = today();
        return new OpeningView(isOpen(), isApproved(), approvals.findAllByOrderByCreatedAtDescIdAsc().stream()
                .map(a -> ApprovalView.of(a, today)).toList());
    }

    public OpeningView setOpen(boolean open) {
        lock();
        if (open && !isApproved()) {
            throw new ApiException(HttpStatus.CONFLICT, "APPROVALS_MISSING",
                    "Car Sharing opens only while the legal and the insurance approval are both valid.");
        }
        if (open != isSwitchedOn()) {
            flip(open);
        }
        return everything();
    }

    public ApprovalView add(ApprovalInput in) {
        if (in.validUntil().isBefore(in.validFrom()) || in.validUntil().isBefore(today())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "APPROVAL_DATES_INVALID",
                    "The last day cannot be before the first day or before today.");
        }
        lock();
        closeIfLapsed();
        var a = new Approval();
        a.kind = in.kind();
        a.approvedBy = in.approvedBy().trim();
        a.document = in.document().trim();
        a.validFrom = in.validFrom();
        a.validUntil = in.validUntil();
        a.recordedBy = CurrentUser.id();
        a.createdAt = Instant.now();
        try {
            a = approvals.saveAndFlush(a);
        } catch (DataIntegrityViolationException e) {
            if (String.valueOf(e.getMostSpecificCause().getMessage()).contains("one_approval_at_a_time")) {
                throw new ApiException(HttpStatus.CONFLICT, "APPROVAL_OVERLAPS",
                        "Another approval of this kind covers some of these days. End it first or choose later dates.");
            }
            throw e;
        }
        return recorded("CREATE", a, null);
    }

    public ApprovalView end(UUID id, String reason) {
        lock();
        var a = approvals.findById(id).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "APPROVAL_NOT_FOUND", "There is no such approval."));
        if (a.endedAt != null) {
            throw new ApiException(HttpStatus.CONFLICT, "APPROVAL_ALREADY_ENDED", "This approval has already ended.");
        }
        var before = ApprovalView.of(a, today());
        a.endedAt = Instant.now();
        a.endedBy = CurrentUser.id();
        a.endReason = reason.trim();
        var ended = recorded("END", approvals.saveAndFlush(a), before);
        closeIfLapsed();
        return ended;
    }

    /** A new approval must not open Car Sharing again without an admin saying so. */
    private void closeIfLapsed() {
        if (isSwitchedOn() && !isApproved()) {
            flip(false);
        }
    }

    private void flip(boolean open) {
        jdbc.sql("INSERT INTO cs_openings (open, changed_by) VALUES (?, ?)").params(open, CurrentUser.id()).update();
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", open ? "OPEN" : "CLOSE", "CAR_SHARING", null, Map.of("open", !open), Map.of("open", open)));
    }

    private boolean isSwitchedOn() {
        return jdbc.sql("SELECT open FROM cs_openings ORDER BY id DESC LIMIT 1").query(Boolean.class).optional().orElse(false);
    }

    private boolean isApproved() {
        var today = today();
        var valid = approvals.findAllByEndedAtIsNull().stream().filter(a -> a.stateOn(today) == State.VALID).toList();
        return Arrays.stream(Kind.values()).allMatch(kind -> valid.stream().anyMatch(a -> a.kind == kind));
    }

    /** Two admins who act at the same moment take turns. */
    private void lock() {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('cs_openings'))").query((row, n) -> 1).single();
    }

    private ApprovalView recorded(String action, Approval a, ApprovalView before) {
        var after = ApprovalView.of(a, today());
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", action, "CS_APPROVAL", a.id, before == null ? null : state(before), state(after)));
        return after;
    }

    private Map<String, Object> state(ApprovalView view) {
        return json.convertValue(view, new TypeReference<>() {});
    }

    private LocalDate today() {
        return LocalDate.now(properties.timeZone());
    }
}
