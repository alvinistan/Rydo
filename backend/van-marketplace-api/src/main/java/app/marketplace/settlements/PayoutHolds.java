package app.marketplace.settlements;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.settlements.PayoutDto.Hold;
import app.marketplace.settlements.PayoutDto.PayoutService;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Stops the money of one owner while a report is looked at. The database refuses a transfer too. */
@Service
@Transactional
class PayoutHolds {

    private final JdbcClient jdbc;
    private final Payouts payouts;
    private final Owners owners;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    PayoutHolds(JdbcClient jdbc, Payouts payouts, Owners owners, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.payouts = payouts;
        this.owners = owners;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    List<Hold> of(PayoutService service, UUID ownerId) {
        return jdbc.sql("""
                SELECT h.id, h.reason, h.placed_at, coalesce(nullif(p.full_name, ''), p.email, '') AS placed_by, h.released_at, coalesce(nullif(r.full_name, ''), r.email) AS released_by
                FROM payout_holds h JOIN users p ON p.id = h.placed_by LEFT JOIN users r ON r.id = h.released_by
                WHERE h.service = ? AND h.owner_id = ? ORDER BY h.placed_at DESC, h.id LIMIT 50
                """).params(service.name(), ownerId).query(Hold.class).list();
    }

    List<Hold> place(PayoutService service, UUID ownerId, String reason) {
        if (owners.find(ownerId).isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "There is no such owner.");
        }
        // A list for the bank that is made right now is finished first.
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR NO KEY UPDATE").param(ownerId).query(Integer.class).single();
        if (payouts.isHeld(service, ownerId)) {
            throw new ApiException(HttpStatus.CONFLICT, "PAYOUT_HELD_ALREADY", "The payouts of this owner are on hold already.");
        }
        var id = jdbc.sql("INSERT INTO payout_holds (owner_id, service, reason, placed_by) VALUES (?, ?, ?, ?) RETURNING id")
                .params(ownerId, service.name(), reason.strip(), CurrentUser.id()).query(UUID.class).single();
        record("PAYOUT_HELD", id, Map.of("reason", reason.strip()));
        events.publishEvent(new PayoutHeld(ownerId, false));
        return of(service, ownerId);
    }

    /** What waited gets its transfer at once and is in the next list for the bank. */
    List<Hold> release(PayoutService service, UUID ownerId) {
        owners.refuseOwnCheck(ownerId, CurrentUser.id());
        var id = jdbc.sql("UPDATE payout_holds SET released_by = ?, released_at = now() WHERE owner_id = ? AND service = ? AND released_at IS NULL RETURNING id")
                .params(CurrentUser.id(), ownerId, service.name()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "PAYOUT_NOT_HELD", "The payouts of this owner are not on hold."));
        payouts.goOn(service, ownerId);
        record("PAYOUT_RELEASED", id, null);
        events.publishEvent(new PayoutHeld(ownerId, true));
        return of(service, ownerId);
    }

    private void record(String action, UUID id, Map<String, Object> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "PAYOUT_HOLD", id, null, after));
    }
}
