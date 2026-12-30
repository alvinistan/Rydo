package app.marketplace.carsharing;

import app.marketplace.carsharing.PricingApprovalDto.ApprovalInput;
import app.marketplace.carsharing.PricingApprovalDto.ApprovalView;
import app.marketplace.carsharing.PricingApprovalDto.ApprovalsView;
import app.marketplace.carsharing.PricingApprovalDto.Kind;
import app.marketplace.carsharing.PricingApprovalDto.PricingMethod;
import app.marketplace.carsharing.PricingApprovalDto.State;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Decides whether private car owners may charge. A way of charging is open only while a legal and an insurance
 * approval are both recorded and valid. The database function cs_pricing_open applies the same rule to trips.
 */
@Service
@Transactional
class PricingApprovals {

    private final PricingApprovalRepository approvals;
    private final AuditRecorder audit;
    private final JsonMapper json;
    private final MarketplaceProperties properties;

    PricingApprovals(
            PricingApprovalRepository approvals, AuditRecorder audit, JsonMapper json, MarketplaceProperties properties) {
        this.approvals = approvals;
        this.audit = audit;
        this.json = json;
        this.properties = properties;
    }

    @Transactional(readOnly = true)
    public List<PricingMethod> openMethods() {
        var today = today();
        var valid = approvals.findAllByEndedAtIsNull().stream().filter(a -> a.stateOn(today) == State.VALID).toList();
        return Arrays.stream(PricingMethod.values())
                .filter(method -> Arrays.stream(Kind.values())
                        .allMatch(kind -> valid.stream().anyMatch(a -> a.pricingMethod == method && a.kind == kind)))
                .toList();
    }

    @Transactional(readOnly = true)
    public ApprovalsView everything() {
        var today = today();
        return new ApprovalsView(openMethods(), approvals.findAllByOrderByCreatedAtDescIdAsc().stream()
                .map(a -> ApprovalView.of(a, today)).toList());
    }

    public ApprovalView add(ApprovalInput in) {
        if (in.validUntil().isBefore(in.validFrom()) || in.validUntil().isBefore(today())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "APPROVAL_DATES_INVALID",
                    "The last day cannot be before the first day or before today.");
        }
        var a = new PricingApproval();
        a.pricingMethod = in.pricingMethod();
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
        var a = approvals.findWithLockById(id).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "APPROVAL_NOT_FOUND", "There is no such approval."));
        if (a.endedAt != null) {
            throw new ApiException(HttpStatus.CONFLICT, "APPROVAL_ALREADY_ENDED", "This approval has already ended.");
        }
        var before = ApprovalView.of(a, today());
        a.endedAt = Instant.now();
        a.endedBy = CurrentUser.id();
        a.endReason = reason.trim();
        return recorded("END", approvals.saveAndFlush(a), before);
    }

    private ApprovalView recorded(String action, PricingApproval a, ApprovalView before) {
        var after = ApprovalView.of(a, today());
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", action, "CS_PRICING_APPROVAL", a.id, before == null ? null : state(before), state(after)));
        return after;
    }

    private Map<String, Object> state(ApprovalView view) {
        return json.convertValue(view, new TypeReference<>() {});
    }

    private LocalDate today() {
        return LocalDate.now(properties.timeZone());
    }
}
