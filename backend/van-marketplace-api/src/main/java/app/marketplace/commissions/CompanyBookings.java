package app.marketplace.commissions;

import app.marketplace.commissions.MoneyDto.CompanyBooking;
import app.marketplace.commissions.MoneyDto.CompanyBookingPage;
import app.marketplace.commissions.MoneyDto.CompanyBookingState;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.releases.PassengerReleases;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Every confirmed booking that a company has or had, with what it earns. Bookings that nobody has paid for are not in it. */
@Service
@Transactional(readOnly = true)
class CompanyBookings {

    private static final int PAGE = 50;

    private record Row(
            long firstLine, String reference, String passenger, int people, boolean fullVan, UUID tripId, Instant departsAt, UUID originId, UUID destinationId,
            BigDecimal fare, BigDecimal commission, BigDecimal earns, boolean cash, String state) {

        boolean travels() {
            return !state.equals("MOVED_AWAY") && !state.equals("CANCELLED");
        }
    }

    private final JdbcClient jdbc;
    private final Owners owners;
    private final PassengerReleases releases;
    private final Places places;

    CompanyBookings(JdbcClient jdbc, Owners owners, PassengerReleases releases, Places places) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.releases = releases;
        this.places = places;
    }

    /** @param before the end of the page before this one */
    CompanyBookingPage list(Long before) {
        var rows = jdbc.sql("""
                WITH mine AS (
                    SELECT c.booking_id, c.owner_id, min(c.line_no) AS first_line, sum(c.commission_amount) AS commission, sum(c.provider_net) AS earns
                    FROM commissions c WHERE c.owner_id = :owner GROUP BY c.booking_id, c.owner_id
                    HAVING min(c.line_no) < :before ORDER BY first_line DESC LIMIT :limit)
                SELECT c.first_line, b.reference,
                  (SELECT p.full_name FROM booking_passengers p WHERE p.booking_id = b.id ORDER BY p.id LIMIT 1) AS passenger,
                  b.booking_type = 'WHOLE_VEHICLE' AS full_van, b.payment_method = 'CASH' AS cash,
                  coalesce(b.passenger_count, (SELECT count(*) FROM booking_passengers p WHERE p.booking_id = b.id))::int AS people,
                  t.id AS trip_id, t.departs_at, t.origin_id, t.destination_id, b.fare_amount AS fare, c.commission, c.earns,
                  CASE WHEN (SELECT owner_id FROM trips WHERE id = b.trip_id) <> c.owner_id THEN 'MOVED_AWAY' ELSE b.status END AS state
                FROM mine c JOIN bookings b ON b.id = c.booking_id CROSS JOIN LATERAL (%s) t ORDER BY c.first_line DESC
                """.formatted(Earnings.TRIP_OF_COMPANY))
                .param("owner", owners.current().id()).param("before", before == null ? Long.MAX_VALUE : before).param("limit", PAGE + 1).query(Row.class).list();
        var shown = releases.shown(PassengerReleases.Service.VAN, rows.stream().map(Row::tripId).collect(Collectors.toSet()));
        var page = rows.subList(0, Math.min(PAGE, rows.size()));
        var where = places.byId(page.stream().flatMap(row -> Stream.of(row.originId(), row.destinationId())).collect(Collectors.toSet()));
        return new CompanyBookingPage(page.stream().map(row -> new CompanyBooking(
                // Who was moved away or has cancelled is no passenger of this company any more.
                shown.contains(row.tripId()) ? row.reference() : null, row.travels() && shown.contains(row.tripId()) ? row.passenger() : null, row.people(), row.fullVan(), row.tripId(), row.departsAt(),
                where.get(row.originId()).name(), where.get(row.destinationId()).name(), row.fare(), row.commission(), row.earns(), row.cash(),
                CompanyBookingState.valueOf(row.state()))).toList(), rows.size() > PAGE ? page.getLast().firstLine() : null);
    }
}
