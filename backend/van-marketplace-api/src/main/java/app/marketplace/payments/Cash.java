package app.marketplace.payments;

import app.marketplace.bookings.BookingMissed;
import app.marketplace.bookings.Bookings;
import app.marketplace.bookings.Bookings.CashTrip;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.Owners;
import app.marketplace.payments.CashDto.Input;
import app.marketplace.payments.CashDto.Missing;
import app.marketplace.payments.CashDto.Passenger;
import app.marketplace.payments.CashDto.Receipt;
import app.marketplace.payments.CashDto.Taken;
import app.marketplace.payments.CashDto.Trip;
import app.marketplace.payments.CashDto.View;
import app.marketplace.users.Accounts;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Cash that passengers pay the driver. What is due counts as collected only when the driver or the company records it. The company keeps
 * the cash, so its payout shrinks by it.
 */
@Service
@Transactional
class Cash {

    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    private record Balance(UUID bookingId, BigDecimal amountDue, BigDecimal amountCollected, BigDecimal outstanding) {}

    private record Collected(UUID id, UUID bookingId, BigDecimal amountCollected, UUID collectedBy, Instant collectedAt, String receiptReference) {}

    private record Open(String reference, UUID ownerId, Instant departsAt, BigDecimal amountDue, BigDecimal outstanding) {}

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final Owners owners;
    private final Accounts accounts;
    private final Ledger ledger;
    private final ApplicationEventPublisher events;
    private final SecureRandom random = new SecureRandom();

    Cash(JdbcClient jdbc, Bookings bookings, Owners owners, Accounts accounts, Ledger ledger, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.owners = owners;
        this.accounts = accounts;
        this.ledger = ledger;
        this.events = events;
    }

    // ---- for the passenger

    /** Confirms an own booking that is paid to the driver. Asking twice changes nothing. */
    View agree(UUID bookingId, String transferNotice) {
        bookings.confirmForCash(bookingId, transferNotice).ifPresent(due ->
                jdbc.sql("INSERT INTO cash_dues (booking_id, amount_due) VALUES (?, ?)").params(due.bookingId(), due.amount()).update());
        return own(bookingId);
    }

    @Transactional(readOnly = true)
    View own(UUID bookingId) {
        var balance = bookings.isOwn(bookingId) ? balances(List.of(bookingId)).get(bookingId) : null;
        if (balance == null) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NO_CASH", "This booking is not paid in cash.");
        }
        return new View(balance.amountDue(), balance.amountCollected(), balance.outstanding(), collections(List.of(bookingId)).getOrDefault(bookingId, List.of()).stream()
                .map(one -> new Receipt(one.receiptReference(), one.amountCollected(), one.collectedAt())).toList());
    }

    // ---- for the driver and the company

    /** @param driver whether the driver of the trip asks, and not its company */
    @Transactional(readOnly = true)
    Trip ofTrip(UUID tripId, boolean driver) {
        return view(bookings.cashOnTrip(tripId, driver));
    }

    Trip collect(UUID tripId, boolean driver, Input in) {
        var trip = bookings.cashOnTrip(tripId, driver);
        var passenger = trip.passengers().stream().filter(one -> one.reference().equalsIgnoreCase(in.booking().strip())).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NO_CASH", "This booking is not paid in cash on this trip."));
        // One after the other, so that the driver and the company cannot both record the same cash.
        jdbc.sql("SELECT 1 FROM cash_dues WHERE booking_id = ? FOR UPDATE").param(passenger.bookingId()).query(Integer.class).single();
        var earlier = jdbc.sql(COLLECTIONS + "WHERE id = ?").param(in.id()).query(Collected.class).optional();
        if (earlier.isPresent()) {
            if (!earlier.get().bookingId().equals(passenger.bookingId()) || earlier.get().amountCollected().compareTo(in.amount()) != 0) {
                throw new ApiException(HttpStatus.CONFLICT, "KEY_REUSED", "This id was used for other cash.");
            }
            return view(trip);
        }
        if (!trip.started()) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_STARTED", "Start the trip first.");
        }
        var before = balances(List.of(passenger.bookingId())).get(passenger.bookingId());
        if (in.amount().compareTo(before.outstanding()) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "CASH_TOO_MUCH", "Only LKR " + before.outstanding() + " is still to collect.");
        }
        var receipt = "RC-" + random.ints(8, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
        jdbc.sql("INSERT INTO cash_collections (id, booking_id, amount_collected, collected_by, collected_at, receipt_reference) VALUES (?, ?, ?, ?, now(), ?)")
                .params(in.id(), passenger.bookingId(), in.amount(), CurrentUser.id(), receipt).update();
        // The company holds this money, so the platform owes it that much less.
        ledger.post(passenger.bookingId(), "Cash taken by the company, " + receipt, List.of(
                new Ledger.Entry(Ledger.Account.OWNER_PAYABLE, trip.ownerId(), in.amount()),
                new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, in.amount().negate())));
        events.publishEvent(new CashCollected(
                passenger.passengerUserId(), passenger.bookingId(), passenger.reference(), trip.company(), in.amount(), receipt, before.outstanding().subtract(in.amount())));
        return view(trip);
    }

    /** Who has paid the driver did come. */
    @EventListener
    void on(BookingMissed event) {
        if (event.cash() && jdbc.sql("SELECT 1 FROM cash_dues WHERE booking_id = ? FOR UPDATE").param(event.bookingId()).query(Integer.class).optional().isPresent()
                && balances(List.of(event.bookingId())).get(event.bookingId()).amountCollected().signum() > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "CASH_WAS_TAKEN", "Cash was taken from this passenger, so they did come.");
        }
    }

    // ---- for admins

    /** Without a record of the cash, the commission of these bookings stays open. */
    @Transactional(readOnly = true)
    List<Missing> missing() {
        var rows = jdbc.sql("""
                SELECT b.reference, t.owner_id, t.departs_at, c.amount_due, c.outstanding
                FROM cash_balances c JOIN bookings b ON b.id = c.booking_id JOIN trips t ON t.id = b.trip_id
                WHERE c.outstanding > 0 AND b.status = 'COMPLETED' AND t.status = 'COMPLETED' ORDER BY t.departs_at, b.reference LIMIT 300
                """).query(Open.class).list();
        var names = owners.names(rows.stream().map(Open::ownerId).collect(Collectors.toSet()));
        return rows.stream().map(row -> new Missing(row.reference(), row.ownerId(), names.get(row.ownerId()), row.departsAt(), row.amountDue(), row.outstanding())).toList();
    }

    // ----

    private Trip view(CashTrip trip) {
        var ids = trip.passengers().stream().map(Bookings.CashPassenger::bookingId).toList();
        var balances = balances(ids);
        var taken = collections(ids);
        var names = accounts.names(taken.values().stream().flatMap(List::stream).map(Collected::collectedBy).collect(Collectors.toSet()));
        return new Trip(
                sum(balances, Balance::amountDue), sum(balances, Balance::amountCollected), sum(balances, Balance::outstanding), trip.started(),
                trip.passengers().stream().map(one -> {
                    var balance = balances.get(one.bookingId());
                    return new Passenger(one.reference(), one.fullName(), one.seats(), balance.amountDue(), balance.amountCollected(), balance.outstanding(),
                            taken.getOrDefault(one.bookingId(), List.of()).stream()
                                    .map(c -> new Taken(c.receiptReference(), c.amountCollected(), c.collectedAt(), names.get(c.collectedBy()))).toList());
                }).toList());
    }

    private Map<UUID, Balance> balances(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql("SELECT booking_id, amount_due, amount_collected, outstanding FROM cash_balances WHERE booking_id IN (:ids)")
                .param("ids", ids).query(Balance.class).list().stream().collect(Collectors.toMap(Balance::bookingId, one -> one));
    }

    private static final String COLLECTIONS = "SELECT id, booking_id, amount_collected, collected_by, collected_at, receipt_reference FROM cash_collections ";

    private Map<UUID, List<Collected>> collections(Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql(COLLECTIONS + "WHERE booking_id IN (:ids) ORDER BY collected_at, id")
                .param("ids", ids).query(Collected.class).list().stream().collect(Collectors.groupingBy(Collected::bookingId));
    }

    private static BigDecimal sum(Map<UUID, Balance> balances, Function<Balance, BigDecimal> amount) {
        return balances.values().stream().map(amount).reduce(BigDecimal.ZERO, BigDecimal::add);
    }
}
