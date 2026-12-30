package app.marketplace.tickets;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingMoved;
import app.marketplace.bookings.Bookings;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.SecretBox;
import java.security.SecureRandom;
import java.util.List;
import java.util.UUID;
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

    /** What the QR code says. It can be made again only with the key of the server, so it need not be stored. */
    private String token(UUID id) {
        return "T1." + secrets.fingerprint("ticket:" + id);
    }

    private String reference() {
        return "TK-" + random.ints(8, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
    }
}
