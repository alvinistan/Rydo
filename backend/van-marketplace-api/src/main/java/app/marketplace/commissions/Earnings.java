package app.marketplace.commissions;

import app.marketplace.locations.Places;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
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

/** What companies have earned with vans, for the payout statements. A line joins one statement and never leaves a closed one. */
@Service
@Transactional(readOnly = true)
public class Earnings {

    @Schema(name = "EarningState")
    public enum State { TRIP_NOT_FINISHED, CASH_OPEN, MONEY_ON_THE_WAY, READY }

    public record Totals(BigDecimal customers, BigDecimal commission, BigDecimal transferred, BigDecimal cash) {}

    @Schema(name = "TripEarning")
    public record OfTrip(
            @NotNull UUID tripId, @NotNull Instant departsAt, @NotNull Instant arrivesAt, @NotNull Places.Name from, @NotNull Places.Name to,
            @NotNull String registrationNumber, @NotNull Integer bookings, @Schema(description = "Passengers who came from another company") @NotNull Integer movedHere,
            @NotNull BigDecimal customers, @Schema(description = "Went back after complaints and is already taken off") @NotNull BigDecimal complaints, @NotNull BigDecimal commission,
            @Schema(description = "Earned with passengers who came from another company, less what left with passengers who were moved away") @NotNull BigDecimal moved,
            @Schema(description = "Passengers paid this to the driver, so the company has it already") @NotNull BigDecimal cash,
            @Schema(description = "What the platform pays. Below zero when the company owes something") @NotNull BigDecimal net, @NotNull State state) {}

    private record Row(
            UUID tripId, Instant departsAt, Instant arrivesAt, UUID originId, UUID destinationId, String registrationNumber, int bookings, int movedHere,
            BigDecimal customers, BigDecimal complaints, BigDecimal commission, BigDecimal moved, BigDecimal cash, BigDecimal net, String state) {}

    /** A passenger may have been moved, so a line counts for the trip of the company that it belongs to. */
    static final String TRIP_OF_COMPANY = """
            SELECT x.* FROM trips x WHERE x.id IN (SELECT b.trip_id UNION SELECT b.original_trip_id UNION SELECT from_trip_id FROM booking_transfers WHERE booking_id = b.id)
            ORDER BY x.owner_id = c.owner_id DESC, x.id = b.trip_id DESC, x.id = b.original_trip_id DESC LIMIT 1""";

    private static final String BY_TRIP = """
            SELECT t.id AS trip_id, t.departs_at, t.arrives_at, t.origin_id, t.destination_id, v.registration_number, count(DISTINCT c.booking_id) AS bookings,
              count(DISTINCT c.booking_id) FILTER (WHERE c.entry = 'TRANSFER_IN') AS moved_here, sum(c.customer_amount) AS customers,
              coalesce(-sum(c.customer_amount) FILTER (WHERE c.entry = 'COMPLAINT'), 0) AS complaints,
              sum(c.commission_amount) AS commission, sum(c.transferred_amount) AS moved, sum(c.cash_amount) AS cash, sum(c.provider_net - c.cash_amount) AS net, %s AS state
            FROM commissions c JOIN bookings b ON b.id = c.booking_id CROSS JOIN LATERAL (%s) t
              JOIN vehicles v ON v.id = t.vehicle_id
            WHERE %s GROUP BY t.id, t.departs_at, t.arrives_at, t.origin_id, t.destination_id, v.registration_number, state ORDER BY t.departs_at, t.id, state
            """;

    private static final String READY = "c.settlement_id IS NULL AND c.owner_id = :owner AND earning_state(c.booking_id, :hours, now()) = 'READY'";

    private final JdbcClient jdbc;
    private final Places places;

    Earnings(JdbcClient jdbc, Places places) {
        this.jdbc = jdbc;
        this.places = places;
    }

    /** Companies with earnings that are in no statement yet. */
    public List<UUID> waitingCompanies() {
        return jdbc.sql("SELECT DISTINCT owner_id FROM commissions WHERE settlement_id IS NULL AND owner_id IS NOT NULL").query(UUID.class).list();
    }

    /** When the oldest line that is ready was written. Empty when nothing is ready. */
    public Optional<Instant> readySince(UUID ownerId, BigDecimal hoursAfterTrip) {
        return jdbc.sql("SELECT created_at FROM commissions c WHERE " + READY + " ORDER BY created_at LIMIT 1")
                .param("owner", ownerId).param("hours", hoursAfterTrip).query((row, n) -> row.getObject(1, OffsetDateTime.class).toInstant()).optional();
    }

    /** Puts everything that is ready into an open statement. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Totals join(UUID settlementId, UUID ownerId, BigDecimal hoursAfterTrip) {
        jdbc.sql("UPDATE commissions c SET settlement_id = :settlement WHERE " + READY)
                .param("settlement", settlementId).param("owner", ownerId).param("hours", hoursAfterTrip).update();
        return jdbc.sql("""
                SELECT coalesce(sum(customer_amount), 0) AS customers, coalesce(sum(commission_amount), 0) AS commission,
                  coalesce(sum(transferred_amount), 0) AS transferred, coalesce(sum(cash_amount), 0) AS cash FROM commissions WHERE settlement_id = ?
                """).param(settlementId).query(Totals.class).single();
    }

    public List<OfTrip> ofStatement(UUID settlementId) {
        return views(jdbc.sql(BY_TRIP.formatted("'READY'", TRIP_OF_COMPANY, "c.settlement_id = ?")).param(settlementId).query(Row.class).list());
    }

    /** What will be in later statements. */
    public List<OfTrip> waiting(UUID ownerId, BigDecimal hoursAfterTrip) {
        return views(jdbc.sql(BY_TRIP.formatted("earning_state(b.id, :hours, now())", TRIP_OF_COMPANY, "c.settlement_id IS NULL AND c.owner_id = :owner"))
                .param("owner", ownerId).param("hours", hoursAfterTrip).query(Row.class).list().stream()
                .filter(row -> row.net().signum() != 0 || row.customers().signum() != 0).toList());
    }

    private List<OfTrip> views(List<Row> rows) {
        var names = places.byId(rows.stream().flatMap(row -> Stream.of(row.originId(), row.destinationId())).collect(Collectors.toSet()));
        return rows.stream().map(row -> new OfTrip(
                row.tripId(), row.departsAt(), row.arrivesAt(), names.get(row.originId()).name(), names.get(row.destinationId()).name(), row.registrationNumber(),
                row.bookings(), row.movedHere(), row.customers(), row.complaints(), row.commission(), row.moved(), row.cash(), row.net(), State.valueOf(row.state()))).toList();
    }
}
