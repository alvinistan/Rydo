package app.marketplace.commissions;

import app.marketplace.bookings.LastMoves;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.commissions.MoneyDto.Decision;
import app.marketplace.commissions.MoneyDto.Difference;
import app.marketplace.commissions.MoneyDto.DifferenceState;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import java.math.RoundingMode;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What is left after a passenger was moved to a cheaper company, for admins. */
@Service
@Transactional
class Differences {

    private static final int MOST = 200;

    private final JdbcClient jdbc;
    private final LastMoves moves;
    private final MoneyTrail trail;
    private final BusinessRules rules;
    private final Owners owners;
    private final AuditRecorder audit;

    Differences(JdbcClient jdbc, LastMoves moves, MoneyTrail trail, BusinessRules rules, Owners owners, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.moves = moves;
        this.trail = trail;
        this.rules = rules;
        this.owners = owners;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    List<Difference> list() {
        return views(moves.recent(MOST));
    }

    /** Counts once. The money is given out only after the trip, so nothing is final for the passenger here. */
    Difference decide(UUID bookingId, Decision decision) {
        var move = moves.forChange(bookingId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such moved booking."));
        if (views(List.of(move)).getFirst().state() != DifferenceState.DECISION_NEEDED) {
            throw new ApiException(HttpStatus.CONFLICT, "NOTHING_TO_DECIDE", "There is nothing to decide about this booking now.");
        }
        jdbc.sql("INSERT INTO difference_decisions (booking_transfer_id, platform_percent, decided_by, reason) VALUES (?, ?, ?, ?)")
                .params(move.id(), decision.platformPercent(), CurrentUser.id(), decision.reason().strip()).update();
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", "DIFFERENCE_DECIDED", "BOOKING", bookingId, null,
                Map.of("platformPercent", decision.platformPercent(), "reason", decision.reason().strip())));
        trail.giveOut(move);
        return views(List.of(move)).getFirst();
    }

    private List<Difference> views(List<LastMoves.Move> list) {
        var sums = trail.sums(list.stream().map(LastMoves.Move::bookingId).toList());
        var names = owners.names(list.stream().flatMap(move -> Stream.of(move.firstOwnerId(), move.ownerId())).collect(Collectors.toSet()));
        var policies = new HashMap<UUID, Map<String, Object>>();
        return list.stream().filter(move -> sums.containsKey(move.bookingId())).map(move -> {
            var money = sums.get(move.bookingId());
            var policy = move.policyId() == null ? null : policies.computeIfAbsent(move.policyId(), id -> rules.byId(id).value());
            var eachTime = policy == null || policy.get("method").equals("EACH_TIME");
            var rest = money.customer().subtract(money.commission());
            var whole = move.receives().add(move.difference());
            // After a late cancellation all parts are smaller in the same proportion.
            var held = money.held().signum() != 0;
            var state = money.held().add(money.platform()).signum() == 0 && !given(move) ? DifferenceState.NOTHING_LEFT
                    : !held ? DifferenceState.GIVEN_OUT : !move.finished() ? DifferenceState.TRIP_NOT_FINISHED
                    : eachTime ? DifferenceState.DECISION_NEEDED : DifferenceState.TRIP_NOT_FINISHED;
            var difference = rest.subtract(whole.signum() == 0 ? rest
                    : rest.multiply(move.receives()).divide(whole, 2, RoundingMode.HALF_UP));
            return new Difference(
                    move.bookingId(), move.reference(), names.get(move.firstOwnerId()), names.get(move.ownerId()), rest, move.ownPrice(), rest.subtract(difference),
                    difference, held || state == DifferenceState.NOTHING_LEFT ? null : money.platform(),
                    held || state == DifferenceState.NOTHING_LEFT ? null : difference.subtract(money.platform()), money.commission().add(money.platform()), eachTime,
                    state, move.movedAt());
        }).toList();
    }

    private boolean given(LastMoves.Move move) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM commissions WHERE booking_transfer_id = ? AND entry = 'DIFFERENCE_SHARE')").param(move.id()).query(Boolean.class).single();
    }
}
