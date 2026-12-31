package app.marketplace.settlements;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.commissions.Earnings;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.owners.PayoutAccounts;
import app.marketplace.settlements.PayoutDto.AdminView;
import app.marketplace.settlements.PayoutDto.Detail;
import app.marketplace.settlements.PayoutDto.Expected;
import app.marketplace.settlements.PayoutDto.Overview;
import app.marketplace.settlements.PayoutDto.PayoutService;
import app.marketplace.settlements.PayoutDto.State;
import app.marketplace.settlements.PayoutDto.View;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Collects on each payout day what every company, and apart from that every car owner, has earned, in one statement. A statement never
 * changes afterwards. Money leaves only for an approved statement and only to the approved account of the same owner, which the database
 * checks again.
 */
@Service
@Transactional
class Payouts {

    private static final Logger log = LoggerFactory.getLogger(Payouts.class);
    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final int MOST_DAYS_LATE = 31;
    /** Card money usually reaches the platform this many days after the trip was paid. Only for the expected date. */
    private static final int DAYS_ON_THE_WAY = 2;

    record Row(
            UUID id, UUID ownerId, PayoutService service, LocalDate payoutOn, BigDecimal customerAmount, BigDecimal commissionAmount, BigDecimal transferredAmount,
            BigDecimal cashAmount, BigDecimal carriedAmount, BigDecimal netAmount, String status, Instant paidAt, UUID transferId, String transferStatus, String reference,
            String failureReason, UUID fileId, String bankCode, String accountLast4, String heldBecause) {

        State state() {
            return switch (status) {
                case "DRAFT" -> State.TO_APPROVE;
                case "CARRIED" -> State.NEXT_TIME;
                case "PAID" -> State.PAID;
                default -> isHeld() ? State.ON_HOLD : transferStatus == null ? State.NO_ACCOUNT : switch (transferStatus) {
                    case "CREATED" -> State.READY;
                    case "RETURNED" -> State.RETURNED;
                    default -> State.SENT;
                };
            };
        }

        /** What the bank has cannot be held any more. */
        private boolean isHeld() {
            return heldBecause != null && !"SENT".equals(transferStatus) && !"PAID".equals(transferStatus);
        }

        View view() {
            return new View(
                    id, service, payoutOn, customerAmount, commissionAmount, transferredAmount, cashAmount, carriedAmount, netAmount, state(), reference,
                    bankCode == null ? null : PayoutAccounts.bank(bankCode), accountLast4, paidAt);
        }
    }

    private static final String SELECT = """
            SELECT s.id, s.owner_id, s.service, s.payout_on, s.customer_amount, s.commission_amount, s.transferred_amount, s.cash_amount, s.carried_amount,
              s.net_amount, s.status, s.paid_at,
              p.id AS transfer_id, p.status AS transfer_status, p.reference, p.failure_reason, p.file_id, a.bank_code, a.account_last4, h.reason AS held_because
            FROM settlements s LEFT JOIN LATERAL (SELECT * FROM payouts WHERE settlement_id = s.id ORDER BY status = 'RETURNED', created_at DESC LIMIT 1) p ON true
              LEFT JOIN owner_bank_accounts a ON a.id = p.bank_account_id
              LEFT JOIN payout_holds h ON h.owner_id = s.owner_id AND h.service = s.service AND h.released_at IS NULL
            WHERE s.status <> 'CANCELLED'\s""";

    private static final String OPEN_BALANCE = """
            FROM settlements s WHERE s.service = :service AND s.status = 'CARRIED' AND s.net_amount <> 0
              AND NOT EXISTS (SELECT 1 FROM settlements n WHERE n.carried_from_id = s.id)\s""";

    private final JdbcClient jdbc;
    private final BusinessRules rules;
    private final EarningSources sources;
    private final Owners owners;
    private final PayoutAccounts accounts;
    private final StatusHistory history;
    private final AuditRecorder audit;
    private final TransactionTemplate transaction;
    private final ZoneId zone;
    private final int hour;
    private final SecureRandom random = new SecureRandom();

    Payouts(
            JdbcClient jdbc, BusinessRules rules, EarningSources sources, Owners owners, PayoutAccounts accounts, StatusHistory history, AuditRecorder audit,
            PlatformTransactionManager transactions, MarketplaceProperties properties, @Value("${PAYOUT_HOUR:12}") int hour) {
        this.jdbc = jdbc;
        this.rules = rules;
        this.sources = sources;
        this.owners = owners;
        this.accounts = accounts;
        this.history = history;
        this.audit = audit;
        this.transaction = new TransactionTemplate(transactions);
        this.zone = properties.timeZone();
        this.hour = hour;
    }

    // ---- the run

    /** From noon on payout days, so that deposits of the morning count. A day that was missed is made up for. */
    @Scheduled(fixedDelayString = "${PAYOUT_CHECK:PT10M}", initialDelayString = "${PAYOUT_CHECK:PT3M}")
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void run() {
        for (var service : PayoutService.values()) {
            run(service);
        }
        // Statements that waited for an approved bank account.
        for (var id : jdbc.sql("SELECT id FROM settlements s WHERE status = 'APPROVED' AND NOT EXISTS (SELECT 1 FROM payouts WHERE settlement_id = s.id)").query(UUID.class).list()) {
            transaction.executeWithoutResult(state -> transfer(lock(id)));
        }
    }

    private void run(PayoutService service) {
        var now = ZonedDateTime.now(zone);
        var last = now.getHour() < hour ? now.toLocalDate().minusDays(1) : now.toLocalDate();
        var from = jdbc.sql("SELECT max(run_on) FROM payout_runs WHERE service = ?").param(service.name()).query((row, n) -> row.getObject(1, LocalDate.class)).list().getFirst();
        var first = from == null ? last : from.plusDays(1).isBefore(last.minusDays(MOST_DAYS_LATE)) ? last.minusDays(MOST_DAYS_LATE) : from.plusDays(1);
        for (var day = first; !day.isAfter(last); day = day.plusDays(1)) {
            if (!runDay(service, day)) {
                return;
            }
        }
    }

    /** One owner after the other, each in its own transaction, so that one problem does not stop the others. */
    private boolean runDay(PayoutService service, LocalDate day) {
        var waiting = new HashSet<>(sources.of(service).waitingOwners());
        waiting.addAll(jdbc.sql("SELECT s.owner_id " + OPEN_BALANCE + "AND s.net_amount > 0").param("service", service.name()).query(UUID.class).list());
        var failed = false;
        for (var owner : waiting) {
            try {
                transaction.executeWithoutResult(state -> settle(service, owner, day));
            } catch (RuntimeException e) {
                log.error("The {} payout statement of owner {} for {} failed and is tried again", service, owner, day, e);
                failed = true;
            }
        }
        if (!failed) {
            jdbc.sql("INSERT INTO payout_runs (service, run_on) VALUES (?, ?) ON CONFLICT DO NOTHING").params(service.name(), day).update();
        }
        return !failed;
    }

    private void settle(PayoutService service, UUID owner, LocalDate day) {
        var earnings = sources.of(service);
        var rule = rules.current("PAYOUT", owner, earnings.productType());
        if (!PayoutDays.pays(rule.value(), day)) {
            return;
        }
        // Two servers take turns here, and the second one finds the statement of the first.
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR NO KEY UPDATE").param(owner).query(Integer.class).single();
        var end = jdbc.sql("SELECT max(upper(period)) FROM settlements WHERE owner_id = ? AND service = ? AND status <> 'CANCELLED'").params(owner, service.name())
                .query((row, n) -> row.getObject(1, LocalDate.class)).list().getFirst();
        if (end != null && end.isAfter(day)) {
            return;
        }
        var minimum = number(rule, "minimumAmount");
        var before = openBalance(service, owner);
        var since = earnings.readySince(owner, number(rule, "hoursAfterTrip"));
        if (since.isEmpty() && !worthPaying(before.map(Balance::amount).orElse(BigDecimal.ZERO), minimum)) {
            return;
        }
        var start = end != null ? end : since.map(at -> LocalDate.ofInstant(at, zone)).filter(at -> at.isBefore(day)).orElse(day);
        var id = jdbc.sql("""
                INSERT INTO settlements (owner_id, service, period, payout_rule_id, payout_on, carried_from_id, carried_amount)
                VALUES (:owner, :service, daterange(:start, :end), :rule, :day, :from, :carried) RETURNING id
                """).param("owner", owner).param("service", service.name()).param("start", start).param("end", day.plusDays(1)).param("rule", rule.id()).param("day", day)
                .param("from", before.map(Balance::id).orElse(null), java.sql.Types.OTHER).param("carried", before.map(Balance::amount).orElse(BigDecimal.ZERO))
                .query(UUID.class).single();
        var sums = earnings.join(id, owner, number(rule, "hoursAfterTrip"));
        var net = jdbc.sql("UPDATE settlements SET customer_amount = ?, commission_amount = ?, transferred_amount = ?, cash_amount = ? WHERE id = ? RETURNING net_amount")
                .params(sums.customers(), sums.commission(), sums.transferred(), sums.cash(), id).query(BigDecimal.class).single();
        history.record(StatusHistory.Kind.SETTLEMENT, id, null, "DRAFT", null, null);
        if (!worthPaying(net, minimum)) {
            set(id, "DRAFT", "CARRIED", null, null);
        } else if ((boolean) rule.value().get("automatic")) {
            set(id, "DRAFT", "APPROVED", null, null);
            transfer(lock(id));
        }
    }

    private static boolean worthPaying(BigDecimal amount, BigDecimal minimum) {
        return amount.signum() > 0 && amount.compareTo(minimum) >= 0;
    }

    /** Prepares the bank transfer, or leaves the statement waiting when the owner has no approved account. */
    private boolean transfer(Row row) {
        var account = accounts.approved(row.ownerId());
        if (!row.status().equals("APPROVED") || account.isEmpty() || (row.transferId() != null && !"RETURNED".equals(row.transferStatus()))
                || isHeld(row.service(), row.ownerId())) {
            return false;
        }
        jdbc.sql("INSERT INTO payouts (settlement_id, owner_id, bank_account_id, amount, channel, reference) VALUES (?, ?, ?, ?, 'BANK_FILE', ?)")
                .params(row.id(), row.ownerId(), account.get().id(), row.netAmount(), reference()).update();
        return true;
    }

    /** Asks after a hold that is being placed right now has finished. */
    boolean isHeld(PayoutService service, UUID ownerId) {
        jdbc.sql("SELECT 1 FROM owners WHERE id = ? FOR SHARE").param(ownerId).query(Integer.class).single();
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM payout_holds WHERE owner_id = ? AND service = ? AND released_at IS NULL)").params(ownerId, service.name())
                .query(Boolean.class).single();
    }

    /** After a hold. What the bank had sent back still waits for an admin. */
    void goOn(PayoutService service, UUID ownerId) {
        for (var id : jdbc.sql("""
                SELECT id FROM settlements s WHERE owner_id = ? AND service = ? AND status = 'APPROVED'
                  AND NOT EXISTS (SELECT 1 FROM payouts WHERE settlement_id = s.id) ORDER BY id
                """).params(ownerId, service.name()).query(UUID.class).list()) {
            transfer(lock(id));
        }
    }

    // ---- for admins

    @Transactional(readOnly = true)
    List<AdminView> list(PayoutService service) {
        var rows = jdbc.sql(SELECT + "AND s.service = ? ORDER BY s.status NOT IN ('DRAFT','APPROVED'), s.payout_on DESC, s.created_at, s.id LIMIT 300").param(service.name()).query(Row.class).list();
        var names = owners.names(rows.stream().map(Row::ownerId).collect(Collectors.toSet()));
        return rows.stream().map(row -> adminView(row, names.get(row.ownerId()))).toList();
    }

    @Transactional(readOnly = true)
    Detail detail(UUID id) {
        var row = find(id, "");
        return new Detail(row.view(), sources.of(row.service()).ofStatement(id));
    }

    AdminView approve(UUID id) {
        var row = lock(id);
        if (row.state() != State.TO_APPROVE) {
            throw wrongState();
        }
        owners.refuseOwnCheck(row.ownerId(), CurrentUser.id());
        jdbc.sql("UPDATE settlements SET approved_by = ? WHERE id = ?").params(CurrentUser.id(), id).update();
        set(id, "DRAFT", "APPROVED", CurrentUser.id(), null);
        transfer(lock(id));
        return recorded(id, "PAYOUT_APPROVED");
    }

    /** A new transfer, to the account that is approved now. The returned one stays on record. */
    AdminView sendAgain(UUID id) {
        var row = lock(id);
        if (row.state() != State.RETURNED) {
            throw wrongState();
        }
        if (!transfer(row)) {
            throw new ApiException(HttpStatus.CONFLICT, "NO_BANK_ACCOUNT", "This owner has no approved bank account.");
        }
        return recorded(id, "PAYOUT_SENT_AGAIN");
    }

    private AdminView recorded(UUID id, String action) {
        var row = find(id, "");
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "SETTLEMENT", id, null, Map.of("amount", row.netAmount())));
        return one(id);
    }

    @Transactional(readOnly = true)
    AdminView one(UUID id) {
        var row = find(id, "");
        return adminView(row, owners.names(List.of(row.ownerId())).get(row.ownerId()));
    }

    // ---- for the owner

    @Transactional(readOnly = true)
    Overview mine(PayoutService service) {
        var owner = owners.current();
        var earnings = sources.of(service);
        var rule = rules.current("PAYOUT", owner.id(), earnings.productType());
        var today = LocalDate.now(zone);
        var done = jdbc.sql("SELECT EXISTS (SELECT 1 FROM payout_runs WHERE service = ? AND run_on = ?)").params(service.name(), today).query(Boolean.class).single();
        var next = PayoutDays.next(rule.value(), done ? today.plusDays(1) : today);
        var hours = number(rule, "hoursAfterTrip");
        var waiting = earnings.waiting(owner.id(), hours);
        var carried = openBalance(service, owner.id()).map(Balance::amount).orElse(BigDecimal.ZERO);
        var ready = waiting.stream().filter(trip -> trip.state() == Earnings.State.READY).map(Earnings.OfTrip::net).reduce(BigDecimal.ZERO, BigDecimal::add);
        var account = accounts.approved(owner.id());
        var heldSince = jdbc.sql("SELECT placed_at FROM payout_holds WHERE owner_id = ? AND service = ? AND released_at IS NULL").params(owner.id(), service.name())
                .query(Instant.class).optional().orElse(null);
        return new Overview(
                next, ready.add(carried), carried, number(rule, "minimumAmount"), account.map(PayoutAccounts.Account::bank).orElse(null),
                account.map(PayoutAccounts.Account::endsWith).orElse(null), heldSince,
                waiting.stream().map(trip -> new Expected(trip, switch (trip.state()) {
                    case READY -> next;
                    case CASH_OPEN, MONEY_ON_THE_WAY -> PayoutDays.next(rule.value(), next.isAfter(today) ? next : today.plusDays(1));
                    case TRIP_NOT_FINISHED -> PayoutDays.next(rule.value(), later(next, LocalDate.ofInstant(
                            trip.arrivesAt().plusSeconds(hours.multiply(BigDecimal.valueOf(3600)).longValue()), zone).plusDays(DAYS_ON_THE_WAY)));
                })).toList(),
                jdbc.sql(SELECT + "AND s.owner_id = ? AND s.service = ? ORDER BY s.payout_on DESC, s.created_at DESC LIMIT 60").params(owner.id(), service.name()).query(Row.class).list()
                        .stream().map(Row::view).toList());
    }

    @Transactional(readOnly = true)
    Detail mine(PayoutService service, UUID id) {
        var row = find(id, "");
        if (row.service() != service || !row.ownerId().equals(owners.current().id())) {
            throw notFound();
        }
        return detail(id);
    }

    // ----

    private record Balance(UUID id, BigDecimal amount) {}

    private Optional<Balance> openBalance(PayoutService service, UUID owner) {
        return jdbc.sql("SELECT s.id, s.net_amount AS amount " + OPEN_BALANCE + "AND s.owner_id = :owner").param("service", service.name()).param("owner", owner).query(Balance.class).optional();
    }

    Row lock(UUID id) {
        return find(id, " FOR UPDATE OF s");
    }

    private Row find(UUID id, String lock) {
        return jdbc.sql(SELECT + "AND s.id = ?" + lock).param(id).query(Row.class).optional().orElseThrow(Payouts::notFound);
    }

    /** @param reason only for the history */
    void set(UUID id, String from, String to, UUID actor, String reason) {
        jdbc.sql("UPDATE settlements SET status = :to, paid_at = CASE WHEN :to = 'PAID' THEN now() END WHERE id = :id").param("to", to).param("id", id).update();
        history.record(StatusHistory.Kind.SETTLEMENT, id, from, to, actor, reason);
    }

    private static AdminView adminView(Row row, String company) {
        return new AdminView(row.view(), row.ownerId(), company, row.transferId(), row.fileId(), row.failureReason(), row.heldBecause());
    }

    private String reference() {
        return "PO-" + random.ints(8, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }

    private static LocalDate later(LocalDate one, LocalDate other) {
        return one.isAfter(other) ? one : other;
    }

    private static BigDecimal number(BusinessRules.Rule rule, String field) {
        return new BigDecimal(rule.value().get(field).toString());
    }

    static ApiException wrongState() {
        return new ApiException(HttpStatus.CONFLICT, "PAYOUT_STATUS_WRONG", "This payout is at another step already.");
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "PAYOUT_NOT_FOUND", "There is no such payout.");
    }
}
