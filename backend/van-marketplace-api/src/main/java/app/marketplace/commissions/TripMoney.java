package app.marketplace.commissions;

import app.marketplace.commissions.MoneyDto.CompanyOfTrip;
import app.marketplace.commissions.MoneyDto.CompanyPayout;
import app.marketplace.commissions.MoneyDto.OfTrip;
import app.marketplace.common.error.ApiException;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Who gets what from a trip, together with the trips that its passengers were moved to or came from. Only then the amounts add up. What a
 * passenger paid or got back counts at the company that sold the booking, also when another company drives.
 */
@Service
@Transactional(readOnly = true)
class TripMoney {

    private record Trip(Instant departsAt, UUID originId, UUID destinationId) {}

    private record Row(UUID ownerId, BigDecimal customers, BigDecimal commission, BigDecimal moved, BigDecimal cash, BigDecimal net, boolean joined) {}

    private record Platform(BigDecimal customers, BigDecimal commission, BigDecimal differences, BigDecimal held, int moved) {}

    private static final String BOOKINGS = """
            WITH on_trip AS (
              SELECT id AS booking_id, trip_id FROM bookings UNION SELECT id, original_trip_id FROM bookings UNION SELECT booking_id, from_trip_id FROM booking_transfers),
            trips_together AS (SELECT DISTINCT b.trip_id FROM on_trip a JOIN on_trip b USING (booking_id) WHERE a.trip_id = :trip),
            lines AS (SELECT * FROM commissions WHERE booking_id IN (SELECT booking_id FROM on_trip JOIN trips_together USING (trip_id)))
            """;

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Places places;

    TripMoney(JdbcClient jdbc, Owners owners, Places places) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.places = places;
    }

    OfTrip of(UUID tripId) {
        var trip = jdbc.sql("SELECT departs_at, origin_id, destination_id FROM trips WHERE id = ?").param(tripId).query(Trip.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
        var rows = jdbc.sql(BOOKINGS + """
                , sold AS (
                  SELECT f.owner_id, sum(l.customer_amount) AS customers, sum(l.commission_amount) AS commission
                  FROM lines l JOIN lines f ON f.booking_id = l.booking_id AND f.entry = 'BOOKING' WHERE l.owner_id IS NOT NULL GROUP BY f.owner_id),
                earned AS (
                  SELECT owner_id, sum(provider_net) AS net, sum(cash_amount) AS cash, bool_and(settlement_id IS NOT NULL) AS joined, min(line_no) AS first
                  FROM lines WHERE owner_id IS NOT NULL GROUP BY owner_id)
                SELECT e.owner_id, coalesce(s.customers, 0) AS customers, coalesce(s.commission, 0) AS commission,
                  e.net - coalesce(s.customers - s.commission, 0) AS moved, e.cash, e.net - e.cash AS net, e.joined
                FROM earned e LEFT JOIN sold s USING (owner_id) ORDER BY e.first
                """).param("trip", tripId).query(Row.class).list();
        var platform = jdbc.sql(BOOKINGS + """
                SELECT coalesce(sum(customer_amount), 0) AS customers, coalesce(sum(commission_amount), 0) AS commission, coalesce(sum(platform_amount), 0) AS differences,
                  coalesce(sum(held_amount), 0) AS held, count(DISTINCT booking_id) FILTER (WHERE entry = 'TRANSFER_IN') AS moved FROM lines
                """).param("trip", tripId).query(Platform.class).single();
        var names = owners.names(rows.stream().map(Row::ownerId).collect(Collectors.toSet()));
        var towns = places.byId(Set.of(trip.originId(), trip.destinationId()));
        List<CompanyOfTrip> companies = rows.stream().map(row -> new CompanyOfTrip(
                names.get(row.ownerId()), row.customers(), row.commission(), row.moved(), row.cash(), row.net(),
                row.net().signum() == 0 ? CompanyPayout.NOTHING : row.joined() ? CompanyPayout.IN_STATEMENT : CompanyPayout.WAITS)).toList();
        return new OfTrip(
                trip.departsAt(), towns.get(trip.originId()).name(), towns.get(trip.destinationId()).name(), platform.moved(), platform.customers(), platform.commission(),
                platform.differences(), platform.held(), companies);
    }
}
