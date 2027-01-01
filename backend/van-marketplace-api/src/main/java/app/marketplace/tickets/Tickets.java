package app.marketplace.tickets;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingMissed;
import app.marketplace.bookings.BookingMoved;
import app.marketplace.bookings.Bookings;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.common.security.SecretBox;
import java.security.SecureRandom;
import java.sql.Types;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** One ticket for each seat, made together with the confirmation of the booking. */
@Service
@Transactional
class Tickets {

    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    private record Row(UUID id, String reference, Integer seatNo, TicketDto.Status status) {}

    private record Issued(UUID id, String reference, UUID bookingId, UUID passengerId, Integer seatNo, TicketDto.Status status, Instant boardedAt) {}

    private static final String ISSUED = "SELECT id, reference, booking_id, passenger_id, seat_no::int AS seat_no, status, boarded_at FROM tickets ";

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final SecretBox secrets;
    private final SecureRandom random = new SecureRandom();

    Tickets(JdbcClient jdbc, Bookings bookings, SecretBox secrets) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.secrets = secrets;
    }

    @EventListener
    void on(BookingConfirmed event) {
        issue(event.bookingId(), event.travellers());
    }

    /** The old tickets stop working at the moment the new ones exist. */
    @EventListener
    void on(BookingMoved event) {
        cancel(event.bookingId());
        issue(event.bookingId(), event.travellers());
    }

    @EventListener
    void on(BookingCancelled event) {
        cancel(event.bookingId());
    }

    private void cancel(UUID bookingId) {
        jdbc.sql("UPDATE tickets SET status = 'CANCELLED' WHERE booking_id = ? AND status = 'ISSUED'").param(bookingId).update();
    }

    private void issue(UUID bookingId, List<BookingConfirmed.Traveller> travellers) {
        for (var traveller : travellers) {
            var id = UUID.randomUUID();
            jdbc.sql("INSERT INTO tickets (id, reference, booking_id, passenger_id, seat_no, token_hash) VALUES (?, ?, ?, ?, ?, ?)")
                    .params(id, reference(), bookingId, traveller.id(), traveller.seatNo(), secrets.fingerprint(token(id))).update();
        }
    }

    @Transactional(readOnly = true)
    List<TicketDto.View> of(UUID bookingId) {
        if (!bookings.isOwn(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
        return jdbc.sql("SELECT id, reference, seat_no::int AS seat_no, status FROM tickets WHERE booking_id = ? AND status <> 'CANCELLED' ORDER BY seat_no").param(bookingId)
                .query(Row.class).list().stream().map(row -> new TicketDto.View(row.reference(), row.seatNo(), token(row.id()), row.status())).toList();
    }

    // ---- at the door of the van

    /** @param driver whether the driver of the trip asks, and not its company */
    @Transactional(readOnly = true)
    TicketDto.Boarding boarding(UUID tripId, boolean driver) {
        var door = bookings.door(tripId, driver);
        var byId = door.bookings().stream().collect(Collectors.toMap(Bookings.AtTheDoor::bookingId, Function.identity()));
        var tickets = byId.isEmpty() ? List.<Issued>of() : jdbc.sql(ISSUED + "WHERE booking_id IN (:ids) AND status IN ('ISSUED','BOARDED') ORDER BY seat_no, reference")
                .param("ids", byId.keySet()).query(Issued.class).list();
        return new TicketDto.Boarding(door.open(), tickets.stream().map(ticket -> {
            var booking = byId.get(ticket.bookingId());
            return new TicketDto.Seat(
                    ticket.reference(), booking.reference(), ticket.passengerId() == null ? null : booking.seats().get(ticket.passengerId()), ticket.boardedAt(), booking.missed(),
                    booking.cash());
        }).toList());
    }

    /** Refusals are answers and not errors, so that they are kept too. */
    TicketDto.Answer board(UUID tripId, TicketDto.Input input) {
        var door = bookings.door(tripId, true);
        if (!door.open()) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_STARTED", "Start the trip first.");
        }
        var ticket = find(input.ticket()).orElse(null);
        var result = check(tripId, door, ticket);
        jdbc.sql("INSERT INTO ticket_scans (ticket_id, trip_id, scanned_by, method, result) VALUES (:ticket, :trip, :by, :method, :result)")
                .param("ticket", ticket == null ? null : ticket.id(), Types.OTHER).param("trip", tripId).param("by", CurrentUser.id())
                .param("method", input.method().name()).param("result", result.name()).update();
        var now = boarding(tripId, true);
        return new TicketDto.Answer(
                result, ticket == null ? null : now.seats().stream().filter(seat -> seat.ticket().equals(ticket.reference())).findFirst().orElse(null), now);
    }

    private TicketDto.Result check(UUID tripId, Bookings.Door door, Issued ticket) {
        if (ticket == null) {
            return TicketDto.Result.UNKNOWN;
        }
        if (ticket.status() == TicketDto.Status.CANCELLED || ticket.status() == TicketDto.Status.EXPIRED) {
            return TicketDto.Result.CANCELLED;
        }
        if (door.bookings().stream().noneMatch(one -> one.bookingId().equals(ticket.bookingId()))) {
            return TicketDto.Result.WRONG_TRIP;
        }
        if (!bookings.comes(tripId, ticket.bookingId())) {
            return TicketDto.Result.CANCELLED;
        }
        return jdbc.sql("UPDATE tickets SET status = 'BOARDED', boarded_at = now(), boarded_by = ? WHERE id = ? AND status = 'ISSUED'").params(CurrentUser.id(), ticket.id()).update() == 1
                ? TicketDto.Result.BOARDED : TicketDto.Result.ALREADY_BOARDED;
    }

    TicketDto.Boarding undo(UUID tripId, String reference) {
        var door = bookings.door(tripId, true);
        var ticket = find(reference).filter(one -> door.bookings().stream().anyMatch(booking -> booking.bookingId().equals(one.bookingId())))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TICKET_NOT_FOUND", "There is no such ticket on this trip."));
        bookings.comes(tripId, ticket.bookingId());
        if (jdbc.sql("UPDATE tickets SET status = 'ISSUED', boarded_at = NULL, boarded_by = NULL WHERE id = ? AND status = 'BOARDED'").param(ticket.id()).update() == 1) {
            jdbc.sql("INSERT INTO ticket_scans (ticket_id, trip_id, scanned_by, method, result) VALUES (?, ?, ?, 'LIST', 'UNDONE')")
                    .params(ticket.id(), tripId, CurrentUser.id()).update();
        }
        return boarding(tripId, true);
    }

    TicketDto.Boarding missed(UUID tripId, String booking, boolean driver) {
        bookings.missed(tripId, booking, driver);
        return boarding(tripId, driver);
    }

    /** Whoever has a ticket on board did come. */
    @EventListener
    void on(BookingMissed event) {
        if (jdbc.sql("SELECT count(*) FROM tickets WHERE booking_id = ? AND status = 'BOARDED'").param(event.bookingId()).query(Integer.class).single() > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_ON_BOARD", "Somebody of this booking is on board.");
        }
    }

    /** The QR code says which ticket it is, and the number is for a phone that the camera cannot read. */
    private Optional<Issued> find(String text) {
        var code = text.strip();
        if (code.startsWith("T1.")) {
            return jdbc.sql(ISSUED + "WHERE token_hash = ?").param(secrets.fingerprint(code)).query(Issued.class).optional();
        }
        // The 8 letters themselves can begin with TK, so TK goes only when 8 others follow.
        var number = code.toUpperCase(Locale.ROOT).replaceAll("[\\s-]", "").replaceFirst("^TK(?=.{8}$)", "");
        return jdbc.sql(ISSUED + "WHERE reference = ?").param("TK-" + number).query(Issued.class).optional();
    }

    /** What the QR code says. It can be made again only with the key of the server, so it need not be stored. */
    private String token(UUID id) {
        return "T1." + secrets.fingerprint("ticket:" + id);
    }

    private String reference() {
        return "TK-" + random.ints(8, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }
}
