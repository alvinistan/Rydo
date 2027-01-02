package app.marketplace.commissions;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingMoved;
import app.marketplace.bookings.BookingsFinished;
import app.marketplace.bookings.HoldEnded;
import app.marketplace.bookings.CashDropped;
import app.marketplace.bookings.LastMoves;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.commissions.MoneyDto.Entry;
import app.marketplace.commissions.MoneyDto.Line;
import app.marketplace.commissions.MoneyDto.Share;
import app.marketplace.commissions.MoneyDto.Trail;
import app.marketplace.common.error.ApiException;
import app.marketplace.owners.Owners;
import app.marketplace.payments.Ledger;
import app.marketplace.refunds.ComplaintRefunded;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Writes who earns what from each booking, line by line. The commission is taken once, when the booking is confirmed. Lines are never
 * edited, and at the end of each transaction the database checks that they add up to the booking.
 */
@Service
@Transactional(propagation = Propagation.MANDATORY)
class MoneyTrail {

    private static final BigDecimal NOTHING = BigDecimal.ZERO;

    /** The columns of a line without its rule. */
    private record NewLine(
            UUID ownerId, Entry entry, UUID moveId, BigDecimal customer, BigDecimal commission, BigDecimal transferred, BigDecimal held, BigDecimal platform, BigDecimal cash) {

        NewLine(UUID ownerId, Entry entry, UUID moveId, BigDecimal customer, BigDecimal commission, BigDecimal transferred, BigDecimal held, BigDecimal platform) {
            this(ownerId, entry, moveId, customer, commission, transferred, held, platform, NOTHING);
        }

        BigDecimal net() {
            return ownerId == null ? NOTHING : customer.subtract(commission).add(transferred);
        }
    }

    /** @param cash what the company of the booking collects itself */
    record Sums(BigDecimal customer, BigDecimal commission, BigDecimal held, BigDecimal platform, BigDecimal cash) {}

    private record Given(UUID ownerId, UUID moveId, UUID ruleId, BigDecimal transferred, BigDecimal platform) {}

    private record Row(
            UUID id, Instant createdAt, Entry entry, UUID ownerId, BigDecimal customerAmount, BigDecimal commissionAmount, BigDecimal providerNet,
            BigDecimal heldAmount, BigDecimal platformAmount) {}

    private final JdbcClient jdbc;
    private final BusinessRules rules;
    private final Owners owners;
    private final Ledger ledger;
    private final LastMoves moves;

    MoneyTrail(JdbcClient jdbc, BusinessRules rules, Owners owners, Ledger ledger, LastMoves moves) {
        this.jdbc = jdbc;
        this.rules = rules;
        this.owners = owners;
        this.ledger = ledger;
        this.moves = moves;
    }

    @EventListener
    void on(BookingConfirmed event) {
        write(event.bookingId(), event.commissionRuleId(), "Booking confirmed", List.of(new NewLine(
                event.ownerId(), Entry.BOOKING, null, event.fare(), commission(event.fare(), event.commissionRuleId()), NOTHING, NOTHING, NOTHING,
                event.cash() ? event.fare() : NOTHING)));
    }

    /** The earnings go with the passenger. The commission stays as it is, and what is left over is held. */
    @EventListener
    void on(BookingMoved event) {
        var money = event.money();
        var before = jdbc.sql("SELECT coalesce(sum(provider_net), 0) FROM commissions WHERE booking_id = ? AND owner_id = ?")
                .params(event.bookingId(), money.fromOwnerId()).query(BigDecimal.class).single();
        var sums = sums(event.bookingId());
        var lines = new ArrayList<>(List.of(
                new NewLine(money.fromOwnerId(), Entry.TRANSFER_OUT, money.moveId(), NOTHING, NOTHING, before.negate(), NOTHING, NOTHING, sums.cash().negate()),
                new NewLine(event.ownerId(), Entry.TRANSFER_IN, money.moveId(), NOTHING, NOTHING, money.receives(), NOTHING, NOTHING, sums.cash())));
        var change = money.difference().subtract(sums.held());
        if (change.signum() != 0) {
            lines.add(new NewLine(null, Entry.DIFFERENCE, money.moveId(), NOTHING, NOTHING, NOTHING, change, NOTHING));
        }
        write(event.bookingId(), money.commissionRuleId(), "Passenger moved to another trip", lines);
    }

    /** The commission applies only to what the passenger does not get back. Company and difference shrink in the same proportion. */
    @EventListener
    void on(BookingCancelled event) {
        if (event.reason() != BookingCancelled.Reason.HELD) {
            // Without the trip there is no cash either, so nobody earns anything.
            goesBack(event.bookingId(), event.ownerId(), event.fare(), event.cash() ? event.fare() : event.refund(), event.commissionRuleId(), "Booking cancelled");
        }
    }

    /** A held ticket was used or paid out, so it is clear now what is left of its booking. */
    @EventListener
    void on(HoldEnded event) {
        goesBack(event.bookingId(), event.ownerId(), event.fare(), event.back(), event.commissionRuleId(), event.refunded() ? "Held ticket paid out" : "Held ticket used");
        moves.forChange(event.bookingId()).ifPresent(this::giveOut);
    }

    private void goesBack(UUID bookingId, UUID ownerId, BigDecimal fare, BigDecimal back, UUID commissionRuleId, String text) {
        if (back.signum() == 0) {
            return;
        }
        var sums = sums(bookingId);
        var kept = fare.subtract(back);
        var commission = commission(kept, commissionRuleId);
        var rest = kept.subtract(commission);
        var restBefore = sums.customer().subtract(sums.commission());
        var held = sums.held().signum() == 0 ? NOTHING : rest.subtract(
                rest.multiply(restBefore.subtract(sums.held())).divide(restBefore, 2, RoundingMode.HALF_UP));
        var lessHeld = held.subtract(sums.held());
        write(bookingId, commissionRuleId, text, List.of(new NewLine(
                ownerId, Entry.REFUND, null, back.negate(), commission.subtract(sums.commission()), lessHeld.negate(), lessHeld, NOTHING,
                sums.cash().negate())));
    }

    /** Nobody pays for this trip, so everything goes back to nothing, also a difference that was already given out. */
    @EventListener
    void on(CashDropped event) {
        var sums = sums(event.bookingId());
        var shares = jdbc.sql("""
                SELECT owner_id, booking_transfer_id AS move_id, rule_id, sum(transferred_amount) AS transferred, sum(platform_amount) AS platform
                FROM commissions WHERE booking_id = ? AND entry = 'DIFFERENCE_SHARE' GROUP BY 1, 2, 3
                """).param(event.bookingId()).query(Given.class).list();
        var lines = new ArrayList<NewLine>();
        var given = NOTHING;
        for (var share : shares) {
            given = given.add(share.transferred()).add(share.platform());
            lines.add(new NewLine(
                    share.ownerId(), Entry.DIFFERENCE_SHARE, share.moveId(), NOTHING, NOTHING, share.transferred().negate(), NOTHING, share.platform().negate()));
        }
        lines.add(new NewLine(
                event.ownerId(), Entry.REFUND, null, event.fare().negate(), sums.commission().negate(), sums.held().add(given), sums.held().negate(), NOTHING, sums.cash().negate()));
        write(event.bookingId(), event.commissionRuleId(), shares.isEmpty() ? null : shares.getFirst().ruleId(), "Passenger did not come", lines);
    }

    /** The trip is over, so what was held can go to whoever the policy names. */
    @EventListener
    void on(BookingsFinished event) {
        event.bookingIds().forEach(id -> moves.forChange(id).ifPresent(this::giveOut));
    }

    /** The commission stays as it is. Who pays for the complaint pays all of it. */
    @EventListener
    void on(ComplaintRefunded event) {
        var back = event.amount().negate();
        write(event.bookingId(), event.commissionRuleId(), "Refund after a complaint", List.of(new NewLine(
                event.payingCompany(), Entry.COMPLAINT, null, back, NOTHING, NOTHING, NOTHING, event.byCompany() ? NOTHING : back)));
    }

    /** Leaves the difference held while the trip is not over, or while an admin still has to decide. */
    void giveOut(LastMoves.Move move) {
        var held = sums(move.bookingId()).held();
        if (held.signum() == 0 || !move.finished() || move.policyId() == null || isOnHold(move.bookingId())) {
            return;
        }
        var policy = rules.byId(move.policyId()).value();
        var percent = policy.get("method").equals("EACH_TIME")
                ? jdbc.sql("SELECT 100 - platform_percent FROM difference_decisions WHERE booking_transfer_id = ?").param(move.id()).query(BigDecimal.class).optional()
                        .orElse(null)
                : new BigDecimal(policy.get("firstCompanyPercent").toString());
        if (percent == null) {
            return;
        }
        var toFirst = held.multiply(percent).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
        var lines = new ArrayList<>(List.of(new NewLine(null, Entry.DIFFERENCE, move.id(), NOTHING, NOTHING, NOTHING, held.negate(), NOTHING)));
        if (held.compareTo(toFirst) != 0) {
            lines.add(new NewLine(null, Entry.DIFFERENCE_SHARE, move.id(), NOTHING, NOTHING, NOTHING, NOTHING, held.subtract(toFirst)));
        }
        if (toFirst.signum() != 0) {
            lines.add(new NewLine(move.firstOwnerId(), Entry.DIFFERENCE_SHARE, move.id(), NOTHING, NOTHING, toFirst, NOTHING, NOTHING));
        }
        write(move.bookingId(), jdbc.sql("SELECT rule_id FROM commissions WHERE booking_id = ? AND entry = 'BOOKING'").param(move.bookingId()).query(UUID.class).single(),
                move.policyId(), "Price difference given out", lines);
    }

    private boolean isOnHold(UUID bookingId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM ticket_holds WHERE booking_id = ? AND status = 'HELD')").param(bookingId).query(Boolean.class).single();
    }

    /** Without what went back after a complaint, which changes neither the commission nor the difference. */
    @Transactional(readOnly = true)
    Map<UUID, Sums> sums(Collection<UUID> bookings) {
        record Of(UUID bookingId, BigDecimal customer, BigDecimal commission, BigDecimal held, BigDecimal platform, BigDecimal cash) {}
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT booking_id, sum(customer_amount) AS customer, sum(commission_amount) AS commission, sum(held_amount) AS held,
                  sum(platform_amount) AS platform, sum(cash_amount) AS cash FROM commissions
                WHERE booking_id IN (:ids) AND entry <> 'COMPLAINT' GROUP BY 1
                """).param("ids", bookings).query(Of.class).list().stream()
                .collect(Collectors.toMap(Of::bookingId, of -> new Sums(of.customer(), of.commission(), of.held(), of.platform(), of.cash())));
    }

    @Transactional(readOnly = true)
    Trail of(String reference) {
        var id = jdbc.sql("SELECT id FROM bookings WHERE reference = upper(?)").param(reference.strip()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
        var rows = jdbc.sql("""
                SELECT id, created_at, entry, owner_id, customer_amount, commission_amount, provider_net, held_amount, platform_amount
                FROM commissions WHERE booking_id = ? ORDER BY line_no
                """).param(id).query(Row.class).list();
        var names = owners.names(rows.stream().map(Row::ownerId).filter(Objects::nonNull).collect(Collectors.toSet()));
        var companies = rows.stream().filter(row -> row.ownerId() != null)
                .collect(Collectors.groupingBy(Row::ownerId, LinkedHashMap::new, Collectors.reducing(NOTHING, Row::providerNet, BigDecimal::add)));
        return new Trail(
                reference.strip().toUpperCase(), id, sum(rows, Row::customerAmount), sum(rows, Row::commissionAmount), sum(rows, Row::heldAmount), sum(rows, Row::platformAmount),
                companies.entrySet().stream().map(share -> new Share(names.get(share.getKey()), share.getValue())).toList(),
                rows.stream().map(row -> new Line(
                        row.id(), row.createdAt(), row.entry(), row.ownerId() == null ? null : names.get(row.ownerId()), row.customerAmount(), row.commissionAmount(),
                        row.providerNet(), row.heldAmount(), row.platformAmount())).toList());
    }

    private void write(UUID booking, UUID rule, String text, List<NewLine> lines) {
        write(booking, rule, null, text, lines);
    }

    /** @param policy the rule that gives out a difference */
    private void write(UUID booking, UUID rule, UUID policy, String text, List<NewLine> lines) {
        var entries = new ArrayList<Ledger.Entry>();
        for (var line : lines) {
            jdbc.sql("""
                    INSERT INTO commissions (booking_id, owner_id, entry, booking_transfer_id, rule_id, customer_amount, commission_amount, transferred_amount,
                      held_amount, platform_amount, provider_net, cash_amount)
                    VALUES (:booking, :owner, :entry, :move, :rule, :customer, :commission, :transferred, :held, :platform, :net, :cash)
                    """).param("booking", booking).param("owner", line.ownerId(), Types.OTHER).param("entry", line.entry().name())
                    .param("move", line.moveId(), Types.OTHER).param("rule", line.entry() == Entry.DIFFERENCE_SHARE ? policy : rule).param("customer", line.customer()).param("commission", line.commission())
                    .param("transferred", line.transferred()).param("held", line.held()).param("platform", line.platform()).param("net", line.net()).param("cash", line.cash()).update();
            entries.add(new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, line.customer()));
            entries.add(new Ledger.Entry(Ledger.Account.PLATFORM_COMMISSION, null, line.commission().negate()));
            entries.add(new Ledger.Entry(Ledger.Account.OWNER_PAYABLE, line.ownerId(), line.net().negate()));
            entries.add(new Ledger.Entry(Ledger.Account.DIFFERENCE_HELD, null, line.held().negate()));
            entries.add(new Ledger.Entry(line.entry() == Entry.COMPLAINT ? Ledger.Account.COMPLAINT_COSTS : Ledger.Account.PLATFORM_DIFFERENCE, null, line.platform().negate()));
        }
        ledger.post(booking, text, entries);
    }

    private Sums sums(UUID booking) {
        return jdbc.sql("""
                SELECT coalesce(sum(customer_amount), 0) AS customer, coalesce(sum(commission_amount), 0) AS commission, coalesce(sum(held_amount), 0) AS held,
                  coalesce(sum(platform_amount), 0) AS platform, coalesce(sum(cash_amount), 0) AS cash
                FROM commissions WHERE booking_id = ? AND entry <> 'COMPLAINT'
                """).param(booking).query(Sums.class).single();
    }

    private BigDecimal commission(BigDecimal amount, UUID rule) {
        return amount.multiply(new BigDecimal(rules.byId(rule).value().get("percent").toString())).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    private static BigDecimal sum(List<Row> rows, Function<Row, BigDecimal> amount) {
        return rows.stream().map(amount).reduce(NOTHING, BigDecimal::add);
    }
}
