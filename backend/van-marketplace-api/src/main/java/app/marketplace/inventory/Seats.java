package app.marketplace.inventory;

import app.marketplace.common.error.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Set;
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

    /** @param total seats that are for sale or sold, without the blocked ones */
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

    /** Deletes the seats of a trip that has ended without passengers, unless an unpaid booking still points to them. */
    public void clear(UUID tripId) {
        jdbc.sql("DELETE FROM trip_seats WHERE trip_id = :trip AND NOT EXISTS (SELECT 1 FROM booking_seats b WHERE b.trip_id = :trip)")
                .param("trip", tripId).update();
    }

    /**
     * Holds these seats for a booking. A seat whose earlier hold has run out counts as free.
     *
     * @throws ApiException SEAT_TAKEN when one of them is not free
     */
    public void hold(UUID tripId, UUID userId, UUID bookingId, Set<Integer> seatNos, Instant until) {
        hold(tripId, userId, bookingId, seatNos, until, "SEAT");
    }

    /** Holds the whole van: every seat that is for sale. All of them must be free. */
    public void holdVan(UUID tripId, UUID userId, UUID bookingId, Instant until) {
        hold(tripId, userId, bookingId, forSale(tripId), until, "WHOLE_VEHICLE");
    }

    /** Sells every seat that is for sale to one booking. */
    public boolean sellVan(UUID tripId, UUID bookingId) {
        return sell(tripId, bookingId, forSale(tripId));
    }

    private Set<Integer> forSale(UUID tripId) {
        return jdbc.sql("SELECT seat_no FROM trip_seats WHERE trip_id = ? AND state <> 'BLOCKED'").param(tripId).query(Integer.class).set();
    }

    private void hold(UUID tripId, UUID userId, UUID bookingId, Set<Integer> seatNos, Instant until, String type) {
        if (!lockFree(tripId, bookingId, seatNos)) {
            if (type.equals("WHOLE_VEHICLE")) {
                throw new ApiException(HttpStatus.CONFLICT, "VAN_NOT_FREE", "This van cannot be hired as a whole, or not any more.");
            }
            throw new ApiException(HttpStatus.CONFLICT, "SEAT_TAKEN", "One of these seats is not free any more. Choose another seat.");
        }
        var hold = jdbc.sql("""
                INSERT INTO seat_holds (trip_id, user_id, booking_id, hold_type, expires_at) VALUES (?, ?, ?, ?, ?) RETURNING id
                """).params(tripId, userId, bookingId, type, OffsetDateTime.ofInstant(until, ZoneOffset.UTC)).query(UUID.class).single();
        jdbc.sql("UPDATE trip_seats SET state = 'HELD', hold_id = :hold, updated_at = now() WHERE trip_id = :trip AND seat_no IN (:seats)")
                .param("hold", hold).param("trip", tripId).param("seats", seatNos).update();
    }

    /**
     * Sells the seats of a booking that has been paid. Also after its hold has run out, as long as nobody else took one.
     *
     * @return false when somebody did, and then nothing is sold
     */
    public boolean sell(UUID tripId, UUID bookingId, Set<Integer> seatNos) {
        if (!lockFree(tripId, bookingId, seatNos)) {
            return false;
        }
        jdbc.sql("""
                UPDATE trip_seats SET state = 'BOOKED', hold_id = NULL, booking_id = :booking, updated_at = now()
                WHERE trip_id = :trip AND seat_no IN (:seats)
                """).param("booking", bookingId).param("trip", tripId).param("seats", seatNos).update();
        jdbc.sql("UPDATE seat_holds SET status = 'CONVERTED' WHERE booking_id = ?").param(bookingId).update();
        return true;
    }

    /** Frees the seats that a booking holds but has not paid. */
    public void letGo(UUID bookingId, boolean expired) {
        jdbc.sql("""
                UPDATE trip_seats SET state = 'AVAILABLE', hold_id = NULL, updated_at = now()
                WHERE state = 'HELD' AND hold_id IN (SELECT id FROM seat_holds WHERE booking_id = ?)
                """).param(bookingId).update();
        jdbc.sql("UPDATE seat_holds SET status = ? WHERE booking_id = ? AND status = 'ACTIVE'").params(expired ? "EXPIRED" : "RELEASED", bookingId).update();
    }

    /** The seats that one booking has, freed because it moves to another trip or its passenger refused that. */
    public void giveBack(UUID tripId, UUID bookingId) {
        jdbc.sql("UPDATE trip_seats SET state = 'AVAILABLE', booking_id = NULL, updated_at = now() WHERE trip_id = ? AND booking_id = ? AND state = 'BOOKED'")
                .params(tripId, bookingId).update();
    }

    /**
     * Takes these seats off sale and puts all others on sale. A seat that somebody has or is paying for stays as it is.
     *
     * @throws ApiException SEAT_IN_USE when one of them has a passenger, or while a group is paying for the whole van
     */
    public void block(UUID tripId, Set<String> labels) {
        jdbc.sql("SELECT 1 FROM trip_seats WHERE trip_id = ? ORDER BY seat_no FOR UPDATE").param(tripId).query(Integer.class).list();
        var vanHeld = jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM seat_holds WHERE trip_id = ? AND hold_type = 'WHOLE_VEHICLE' AND status = 'ACTIVE' AND expires_at > now())
                """).param(tripId).query(Boolean.class).single();
        var taken = ofTrip(tripId).stream().filter(seat -> labels.contains(seat.label()) && (seat.state().equals("HELD") || seat.state().equals("BOOKED")))
                .map(Seat::label).toList();
        if (vanHeld || !taken.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "SEAT_IN_USE", vanHeld ? "A group is paying for the whole van at this moment."
                    : "Somebody has booked or is booking: seat " + String.join(", ", taken) + ".");
        }
        for (var seat : ofTrip(tripId)) {
            var block = labels.contains(seat.label());
            if (block ? !seat.state().equals("BLOCKED") : seat.state().equals("BLOCKED")) {
                jdbc.sql("UPDATE trip_seats SET state = ?, hold_id = NULL, updated_at = now() WHERE trip_id = ? AND seat_no = ? AND state <> 'BOOKED'")
                        .params(block ? "BLOCKED" : "AVAILABLE", tripId, seat.seatNo()).update();
            }
        }
    }

    private boolean lockFree(UUID tripId, UUID bookingId, Set<Integer> seatNos) {
        // Always in the same order, so that two bookings of the same seats cannot block each other.
        var locked = jdbc.sql("""
                SELECT s.seat_no FROM trip_seats s WHERE s.trip_id = :trip AND s.seat_no IN (:seats) ORDER BY s.seat_no FOR UPDATE
                """).param("trip", tripId).param("seats", seatNos).query(Integer.class).list();
        // Read again after waiting for the lock: the holds may have changed meanwhile.
        var ready = jdbc.sql("SELECT count(*)" + FROM + """
                WHERE s.trip_id = :trip AND s.seat_no IN (:seats)
                  AND (s.state = 'AVAILABLE' OR s.state = 'HELD' AND (h.booking_id = :booking OR h.status <> 'ACTIVE' OR h.expires_at <= now()))
                """).param("trip", tripId).param("seats", seatNos).param("booking", bookingId).query(Integer.class).single();
        return locked.size() == seatNos.size() && ready == seatNos.size();
    }

    @Transactional(readOnly = true)
    public List<Seat> ofTrip(UUID tripId) {
        return jdbc.sql("SELECT s.seat_no, s.label, s.ladies_designated AS ladies, " + STATE + " AS state" + FROM + "WHERE s.trip_id = ? ORDER BY s.seat_no")
                .param(tripId).query(Seat.class).list();
    }

    @Transactional(readOnly = true)
    public Map<UUID, Counts> counts(Collection<UUID> tripIds) {
        return tripIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT trip_id, count(*) FILTER (WHERE now_state <> 'BLOCKED') AS total, count(*) FILTER (WHERE now_state = 'AVAILABLE') AS free,
                       count(*) FILTER (WHERE now_state = 'HELD') AS held, count(*) FILTER (WHERE now_state = 'BOOKED') AS booked
                FROM (SELECT s.trip_id, %s AS now_state %s WHERE s.trip_id IN (:ids)) x GROUP BY trip_id
                """.formatted(STATE, FROM)).param("ids", tripIds).query(Counts.class).list().stream().collect(Collectors.toMap(Counts::tripId, counts -> counts));
    }

    private static ApiException sold() {
        return new ApiException(HttpStatus.CONFLICT, "TRIP_HAS_PASSENGERS", "Somebody has booked or is booking this trip.");
    }
}
