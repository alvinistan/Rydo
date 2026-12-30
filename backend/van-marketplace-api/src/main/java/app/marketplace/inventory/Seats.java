package app.marketplace.inventory;

import app.marketplace.common.error.ApiException;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The seats of each trip. One row for each seat with room for one holder, so a seat cannot be sold twice. */
@Service
@Transactional
public class Seats {

    public record NewSeat(String label, boolean ladies, boolean blocked) {}

    /** A seat whose hold has run out is free, also before the hold is cleaned up. */
    public record Seat(int seatNo, String label, boolean ladies, String state) {}

    public record Counts(UUID tripId, int total, int free, int held, int booked) {

        public boolean untouched() {
            return held == 0 && booked == 0;
        }
    }

    private static final String STATE =
            "CASE WHEN s.state = 'HELD' AND (h.status <> 'ACTIVE' OR h.expires_at <= now()) THEN 'AVAILABLE' ELSE s.state END";
    private static final String FROM = " FROM trip_seats s LEFT JOIN seat_holds h ON h.id = s.hold_id ";

    private final JdbcClient jdbc;

    Seats(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Puts the seats of a trip on sale. The trip has as many passenger seats as the list is long. */
    public void create(UUID tripId, List<NewSeat> seats) {
        for (int i = 0; i < seats.size(); i++) {
            var seat = seats.get(i);
            jdbc.sql("INSERT INTO trip_seats (trip_id, seat_no, passenger_seats, label, ladies_designated, state) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(tripId, i + 1, seats.size(), seat.label(), seat.ladies(), seat.blocked() ? "BLOCKED" : "AVAILABLE").update();
        }
    }

    /** Takes the seats off sale. Refused once somebody has or had one, because bookings point to them. */
    public void remove(UUID tripId) {
        jdbc.sql("SELECT 1 FROM trip_seats WHERE trip_id = ? FOR UPDATE").param(tripId).query(Integer.class).list();
        if (counts(List.of(tripId)).values().stream().anyMatch(counts -> !counts.untouched())) {
            throw sold();
        }
        try {
            jdbc.sql("DELETE FROM trip_seats WHERE trip_id = ?").param(tripId).update();
        } catch (DataIntegrityViolationException e) {
            throw sold();
        }
    }

    @Transactional(readOnly = true)
    public List<Seat> ofTrip(UUID tripId) {
        return jdbc.sql("SELECT s.seat_no, s.label, s.ladies_designated AS ladies, " + STATE + " AS state" + FROM + "WHERE s.trip_id = ? ORDER BY s.seat_no")
                .param(tripId).query(Seat.class).list();
    }

    @Transactional(readOnly = true)
    public Map<UUID, Counts> counts(Collection<UUID> tripIds) {
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT trip_id, count(*) AS total, count(*) FILTER (WHERE now_state = 'AVAILABLE') AS free,
                       count(*) FILTER (WHERE now_state = 'HELD') AS held, count(*) FILTER (WHERE now_state = 'BOOKED') AS booked
                FROM (SELECT s.trip_id, %s AS now_state %s WHERE s.trip_id IN (:ids)) x GROUP BY trip_id
                """.formatted(STATE, FROM)).param("ids", tripIds).query(Counts.class).stream().collect(Collectors.toMap(Counts::tripId, counts -> counts));
    }

    private static ApiException sold() {
        return new ApiException(HttpStatus.CONFLICT, "TRIP_HAS_PASSENGERS", "Somebody has booked or is booking this trip.");
    }
}
