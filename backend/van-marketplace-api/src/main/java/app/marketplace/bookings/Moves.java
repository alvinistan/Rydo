package app.marketplace.bookings;

import app.marketplace.bookings.TransferDto.Answer;
import app.marketplace.bookings.TransferDto.Move;
import app.marketplace.bookings.TransferDto.Silence;
import app.marketplace.bookings.TransferDto.Terms;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Reads the moves of bookings to other trips and the answers of the passengers. */
@Component
class Moves {

    /** The last time that a company or an admin moved a booking. The two amounts and their rule are those of the trip it is on now. */
    record Row(
            UUID id, UUID bookingId, UUID fromTripId, UUID toTripId, UUID refusalRuleId, UUID differenceRuleId, Instant createdAt, String response,
            BigDecimal refundAmount, BigDecimal customerAmount, BigDecimal providerAmount, BigDecimal differenceAmount, int seatCount, UUID nowOnTripId,
            String bookingStatus, boolean cash) {}

    /** Every seat that a booking has had. */
    record Seat(UUID bookingId, UUID tripId, String label, boolean released) {}

    private static final String SELECT = """
            SELECT m.id, m.booking_id, m.from_trip_id, m.to_trip_id, t.refusal_rule_id, now.difference_rule_id, m.created_at, r.response, r.refund_amount,
                   m.customer_amount, now.provider_amount, now.difference_amount, m.seat_count::int AS seat_count, b.trip_id AS now_on_trip_id, b.status AS booking_status, b.payment_method = 'CASH' AS cash
            FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id JOIN bookings b ON b.id = m.booking_id
            CROSS JOIN LATERAL (
                SELECT l.provider_amount, l.difference_amount, lt.difference_rule_id FROM booking_transfers l JOIN trip_transfers lt ON lt.id = l.transfer_id
                WHERE l.booking_id = b.id AND l.to_trip_id = b.trip_id ORDER BY l.created_at DESC LIMIT 1) now
            LEFT JOIN transfer_responses r ON r.booking_transfer_id = m.id
            WHERE t.requested_as <> 'CUSTOMER'\s""";

    private final JdbcClient jdbc;
    private final TripSales trips;
    private final BusinessRules rules;

    Moves(JdbcClient jdbc, TripSales trips, BusinessRules rules) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.rules = rules;
    }

    Map<UUID, Row> latest(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : jdbc.sql(SELECT + "AND m.booking_id IN (:ids) ORDER BY m.created_at").param("ids", bookings).query(Row.class).list()
                .stream().collect(Collectors.toMap(Row::bookingId, row -> row, (earlier, later) -> later));
    }

    /** What the company of this trip gets for each booking that was moved to it. */
    Map<UUID, BigDecimal> arrivals(Collection<UUID> bookings, UUID tripId) {
        record Arrival(UUID bookingId, BigDecimal amount) {}
        return bookings.isEmpty() ? Map.of() : jdbc.sql("SELECT booking_id, provider_amount AS amount FROM booking_transfers WHERE to_trip_id = :trip AND booking_id IN (:ids) ORDER BY created_at")
                .param("trip", tripId).param("ids", bookings).query(Arrival.class).list().stream()
                .collect(Collectors.toMap(Arrival::bookingId, Arrival::amount, (earlier, later) -> later));
    }

    List<Row> from(UUID tripId) {
        return jdbc.sql(SELECT + "AND m.from_trip_id = ? ORDER BY m.created_at, m.id").param(tripId).query(Row.class).list();
    }

    Map<UUID, Move> views(Collection<UUID> bookings) {
        var rows = latest(bookings);
        if (rows.isEmpty()) {
            return Map.of();
        }
        var summaries = trips.summaries(rows.values().stream().flatMap(row -> List.of(row.fromTripId(), row.toTripId()).stream()).collect(Collectors.toSet()));
        var seats = seats(rows.keySet());
        return rows.values().stream().collect(Collectors.toMap(Row::bookingId, row -> {
            var from = summaries.get(row.fromTripId());
            var terms = terms(row.refusalRuleId());
            var until = answerBy(terms, summaries.get(row.toTripId()).departsAt());
            return new Move(
                    from.company(), from.departsAt(),
                    seats.stream().filter(seat -> seat.bookingId().equals(row.bookingId()) && seat.tripId().equals(row.fromTripId())).map(Seat::label).toList(),
                    row.createdAt(), answer(row, until), until, terms.mayRefuse(), terms.mayChooseOther(),
                    row.refundAmount() == null ? refund(terms, row) : row.refundAmount(), terms.withoutAnswer());
        }));
    }

    List<Seat> seats(Collection<UUID> bookings) {
        return jdbc.sql("""
                SELECT s.booking_id, s.trip_id, t.label, s.released_at IS NOT NULL AS released
                FROM booking_seats s JOIN trip_seats t ON t.trip_id = s.trip_id AND t.seat_no = s.seat_no WHERE s.booking_id IN (:ids) ORDER BY s.seat_no
                """).param("ids", bookings).query(Seat.class).list();
    }

    Terms terms(UUID ruleId) {
        return terms(rules.byId(ruleId));
    }

    static Terms terms(BusinessRules.Rule rule) {
        var value = rule.value();
        return new Terms(
                (Boolean) value.get("allowed"), (Boolean) value.get("offerOtherTrip"), new BigDecimal(value.get("refundPercent").toString()),
                new BigDecimal(value.get("answerUntilHours").toString()), Silence.valueOf(value.get("withoutAnswer").toString()));
    }

    static Instant answerBy(Terms terms, Instant departsAt) {
        return before(departsAt, terms.answerUntilHours());
    }

    static Instant before(Instant departsAt, BigDecimal hours) {
        return departsAt.minus(Duration.ofSeconds(hours.multiply(BigDecimal.valueOf(3600)).longValue()));
    }

    /** Who wanted to pay the driver has paid nothing yet. */
    static BigDecimal refund(Terms terms, Row move) {
        return move.cash() ? BigDecimal.ZERO : move.customerAmount().multiply(terms.refundPercent()).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    static Answer answer(Row row, Instant until) {
        if (row.response() != null) {
            return Answer.valueOf(row.response());
        }
        return row.nowOnTripId().equals(row.toTripId()) && row.bookingStatus().equals("CONFIRMED") && Instant.now().isBefore(until) ? Answer.WAITING : Answer.NONE;
    }
}
