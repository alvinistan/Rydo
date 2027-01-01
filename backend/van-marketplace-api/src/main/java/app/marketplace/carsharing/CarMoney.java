package app.marketplace.carsharing;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.carsharing.CarMoneyDto.Earnings;
import app.marketplace.carsharing.CarMoneyDto.TripEarnings;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.payments.Ledger;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Types;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * What each booking of a shared car brings to its owner and to the platform. The commission is taken once, on the seat prices, at the
 * rate of the day of the booking. The service fee belongs to the platform. A refund gives back its part of both.
 */
@Service
class CarMoney {

    /** @param fee the service fee of the passenger, on top of the fare */
    record Booking(UUID id, UUID ownerId, UUID commissionRuleId, BigDecimal fare, BigDecimal fee) {}

    private record Row(
            UUID tripId, UUID originId, UUID destinationId, Instant departsAt, CarTripDto.Status status, int seats, BigDecimal fares, BigDecimal commission,
            BigDecimal earns) {}

    private final JdbcClient jdbc;
    private final BusinessRules rules;
    private final Ledger ledger;
    private final Owners owners;
    private final Places places;

    CarMoney(JdbcClient jdbc, BusinessRules rules, Ledger ledger, Owners owners, Places places) {
        this.jdbc = jdbc;
        this.rules = rules;
        this.ledger = ledger;
        this.owners = owners;
        this.places = places;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    void paid(Booking booking) {
        write(booking, "BOOKING", null, booking.fare(), booking.fee(), commission(booking, booking.fare()), "Booking confirmed");
    }

    /** The commission applies only to the part of the fare that the passenger does not get back. */
    @Transactional(propagation = Propagation.MANDATORY)
    void refunded(Booking booking, UUID refund, BigDecimal fareBack, BigDecimal feeBack) {
        var less = commission(booking, booking.fare().subtract(fareBack)).subtract(commission(booking, booking.fare()));
        write(booking, "REFUND", refund, fareBack.negate(), feeBack.negate(), less, "Booking cancelled");
    }

    /** The commission stays. What the platform pays leaves the earning of the owner as it is. */
    @Transactional(propagation = Propagation.MANDATORY)
    void complained(UUID booking, UUID ownerId, UUID refund, BigDecimal amount, boolean byOwner) {
        jdbc.sql("""
                INSERT INTO cs_money_lines (booking_id, owner_id, entry, refund_id, customer_amount, fee_amount, commission_amount)
                VALUES (?, ?, 'COMPLAINT', ?, ?, ?, 0)
                """).params(booking, ownerId, refund, amount.negate(), byOwner ? BigDecimal.ZERO : amount.negate()).update();
        ledger.postCar(booking, "Refund after a complaint", List.of(
                new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, amount.negate()),
                new Ledger.Entry(byOwner ? Ledger.Account.OWNER_PAYABLE : Ledger.Account.COMPLAINT_COSTS, byOwner ? ownerId : null, amount)));
    }

    private void write(Booking booking, String entry, UUID refund, BigDecimal fare, BigDecimal fee, BigDecimal commission, String text) {
        jdbc.sql("""
                INSERT INTO cs_money_lines (booking_id, owner_id, entry, refund_id, customer_amount, fee_amount, commission_amount)
                VALUES (:booking, :owner, :entry, :refund, :customer, :fee, :commission)
                """).param("booking", booking.id()).param("owner", booking.ownerId()).param("entry", entry).param("refund", refund, Types.OTHER)
                .param("customer", fare.add(fee)).param("fee", fee).param("commission", commission).update();
        ledger.postCar(booking.id(), text, List.of(
                new Ledger.Entry(Ledger.Account.CUSTOMER_PREPAYMENT, null, fare.add(fee)),
                new Ledger.Entry(Ledger.Account.SERVICE_FEES, null, fee.negate()),
                new Ledger.Entry(Ledger.Account.PLATFORM_COMMISSION, null, commission.negate()),
                new Ledger.Entry(Ledger.Account.OWNER_PAYABLE, booking.ownerId(), commission.subtract(fare))));
    }

    private BigDecimal commission(Booking booking, BigDecimal fare) {
        return fare.multiply(new BigDecimal(rules.byId(booking.commissionRuleId()).value().get("percent").toString()))
                .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    /** The trips of the owner who is logged in that have brought something, the latest first. */
    @Transactional(readOnly = true)
    Earnings earnings() {
        var rows = jdbc.sql("""
                SELECT t.id AS trip_id, t.origin_id, t.destination_id, t.departs_at, t.status, m.fares, m.commission, m.earns,
                  (SELECT coalesce(sum(b.seat_count), 0) FROM cs_bookings b WHERE b.trip_id = t.id AND b.status IN ('CONFIRMED','COMPLETED','NO_SHOW'))::int AS seats
                FROM cs_trips t JOIN (
                  SELECT b.trip_id, sum(l.customer_amount - l.fee_amount) AS fares, sum(l.commission_amount) AS commission, sum(l.owner_amount) AS earns
                  FROM cs_money_lines l JOIN cs_bookings b ON b.id = l.booking_id WHERE l.owner_id = ? GROUP BY b.trip_id) m ON m.trip_id = t.id
                WHERE m.fares > 0 OR m.earns <> 0 ORDER BY t.departs_at DESC LIMIT 200
                """).param(owners.current().id()).query(Row.class).list();
        var names = places.byId(rows.stream().flatMap(row -> Stream.of(row.originId(), row.destinationId())).collect(Collectors.toSet()));
        return new Earnings(
                sum(rows.stream().filter(row -> row.status() != CarTripDto.Status.COMPLETED && row.status() != CarTripDto.Status.CANCELLED)),
                sum(rows.stream().filter(row -> row.status() == CarTripDto.Status.COMPLETED || row.status() == CarTripDto.Status.CANCELLED)),
                rows.stream().map(row -> new TripEarnings(
                        row.tripId(), names.get(row.originId()).name(), names.get(row.destinationId()).name(), row.departsAt(), row.status(), row.seats(), row.fares(),
                        row.commission(), row.earns())).toList());
    }

    private static BigDecimal sum(Stream<Row> rows) {
        return rows.map(Row::earns).reduce(BigDecimal.ZERO, BigDecimal::add);
    }
}
