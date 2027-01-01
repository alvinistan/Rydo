package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** What car owners have earned with shared trips, for the payout statements. A line joins one statement and never leaves a closed one. */
@Service
@Transactional(readOnly = true)
public class CarEarnings {

    public enum State { TRIP_NOT_FINISHED, MONEY_ON_THE_WAY, READY }

    /** @param fares what the passengers paid for seats, without the service fee */
    public record Totals(BigDecimal fares, BigDecimal commission) {}

    public record OfTrip(
            UUID tripId, Instant departsAt, Instant arrivesAt, Places.Name from, Places.Name to, String registrationNumber, int bookings,
            BigDecimal fares, BigDecimal commission, BigDecimal earns, State state) {}

    private record Row(
            UUID tripId, Instant departsAt, Instant arrivesAt, UUID originId, UUID destinationId, String registrationNumber, int bookings,
            BigDecimal fares, BigDecimal commission, BigDecimal earns, String state) {}

    private static final String BY_TRIP = """
            SELECT t.id AS trip_id, t.departs_at, t.arrives_at, t.origin_id, t.destination_id, v.registration_number, count(DISTINCT l.booking_id) AS bookings,
              sum(l.customer_amount - l.fee_amount) AS fares, sum(l.commission_amount) AS commission, sum(l.owner_amount) AS earns, %s AS state
            FROM cs_money_lines l JOIN cs_bookings b ON b.id = l.booking_id JOIN cs_trips t ON t.id = b.trip_id JOIN vehicles v ON v.id = t.vehicle_id
            WHERE %s GROUP BY t.id, v.registration_number, state ORDER BY t.departs_at, t.id, state
            """;

    private static final String READY = "l.settlement_id IS NULL AND l.owner_id = :owner AND cs_earning_state(l.booking_id, :hours, now()) = 'READY'";

    private final JdbcClient jdbc;
    private final Places places;

    CarEarnings(JdbcClient jdbc, Places places) {
        this.jdbc = jdbc;
        this.places = places;
    }

    /** Owners with earnings that are in no statement yet. */
    public List<UUID> waitingOwners() {
        return jdbc.sql("SELECT DISTINCT owner_id FROM cs_money_lines WHERE settlement_id IS NULL").query(UUID.class).list();
    }

    /** When the oldest line that is ready was written. Empty when nothing is ready. */
    public Optional<Instant> readySince(UUID ownerId, BigDecimal hoursAfterTrip) {
        return jdbc.sql("SELECT created_at FROM cs_money_lines l WHERE " + READY + " ORDER BY created_at LIMIT 1")
                .param("owner", ownerId).param("hours", hoursAfterTrip).query((row, n) -> row.getObject(1, OffsetDateTime.class).toInstant()).optional();
    }

    /** Puts everything that is ready into an open statement. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Totals join(UUID settlementId, UUID ownerId, BigDecimal hoursAfterTrip) {
        jdbc.sql("UPDATE cs_money_lines l SET settlement_id = :settlement WHERE " + READY)
                .param("settlement", settlementId).param("owner", ownerId).param("hours", hoursAfterTrip).update();
        return jdbc.sql("""
                SELECT coalesce(sum(customer_amount - fee_amount), 0) AS fares, coalesce(sum(commission_amount), 0) AS commission
                FROM cs_money_lines WHERE settlement_id = ?
                """).param(settlementId).query(Totals.class).single();
    }

    public List<OfTrip> ofStatement(UUID settlementId) {
        return views(jdbc.sql(BY_TRIP.formatted("'READY'", "l.settlement_id = ?")).param(settlementId).query(Row.class).list());
    }

    /** What will be in later statements. */
    public List<OfTrip> waiting(UUID ownerId, BigDecimal hoursAfterTrip) {
        return views(jdbc.sql(BY_TRIP.formatted("cs_earning_state(b.id, :hours, now())", "l.settlement_id IS NULL AND l.owner_id = :owner"))
                .param("owner", ownerId).param("hours", hoursAfterTrip).query(Row.class).list().stream().filter(row -> row.fares().signum() != 0 || row.earns().signum() != 0).toList());
    }

    private List<OfTrip> views(List<Row> rows) {
        var names = places.byId(rows.stream().flatMap(row -> Stream.of(row.originId(), row.destinationId())).collect(Collectors.toSet()));
        return rows.stream().map(row -> new OfTrip(
                row.tripId(), row.departsAt(), row.arrivesAt(), names.get(row.originId()).name(), names.get(row.destinationId()).name(), row.registrationNumber(),
                row.bookings(), row.fares(), row.commission(), row.earns(), State.valueOf(row.state()))).toList();
    }
}
