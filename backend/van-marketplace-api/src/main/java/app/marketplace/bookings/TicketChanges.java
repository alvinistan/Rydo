package app.marketplace.bookings;

import app.marketplace.bookings.ChangeDto.Hold;
import app.marketplace.bookings.ChangeDto.HoldStatus;
import app.marketplace.bookings.ChangeDto.Trips;
import app.marketplace.common.Gender;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.inventory.Seats;
import app.marketplace.trips.TripMoves;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Passengers travel on another date. They move their seats at once, or they hold the ticket and use its token later. In both cases the first
 * booking ends and a new one starts, which is paid with the value of the first. An admin can do the same for them, with a reason.
 */
@Service
@Transactional
class TicketChanges {

    /** How long seats wait for a passenger who did not ask for the move and still has to pay the rest. */
    private static final Duration TIME_TO_PAY = Duration.ofHours(3);

    private final Bookings bookings;
    private final Changes changes;
    private final TripSales trips;
    private final TripMoves tripMoves;
    private final Seats seats;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    TicketChanges(
            Bookings bookings, Changes changes, TripSales trips, TripMoves tripMoves, Seats seats, AuditRecorder audit, ApplicationEventPublisher events) {
        this.bookings = bookings;
        this.changes = changes;
        this.trips = trips;
        this.tripMoves = tripMoves;
        this.seats = seats;
        this.audit = audit;
        this.events = events;
    }

    // ---- moving seats

    @Transactional(readOnly = true)
    Trips tripsFor(UUID bookingId, LocalDate day) {
        var booking = bookings.view(bookingId);
        return trips(bookingId, booking.tripId(), booking.fare(), day);
    }

    /**
     * Moves the seats of a booking to another trip on the same route. When the new trip costs more, this happens as soon as the rest is paid.
     *
     * @param reason of the admin, or null when the passenger asks
     * @return the new booking
     */
    BookingDto.View move(UUID bookingId, UUID tripId, BigDecimal price, String reason) {
        lockTrips(bookings.view(bookingId).tripId(), tripId);
        var paid = bookings.paidSeats(bookingId);
        var settings = changes.settings();
        if (reason == null && !settings.move()) {
            throw new ApiException(HttpStatus.CONFLICT, "MOVE_OFF", "Seats cannot be moved at the moment.");
        }
        if (!Instant.now().isBefore(Moves.before(paid.trip().departsAt(), settings.moveUntilHours()))) {
            throw new ApiException(HttpStatus.CONFLICT, "MOVE_TOO_LATE", "It is too late to move these seats.");
        }
        return start(paid.id(), null, paid.fare(), paid.percent(), tripId, price, reason);
    }

    private void lockTrips(UUID from, UUID to) {
        if (from.equals(to) || !tripMoves.sameRoute(from, to)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "OTHER_ROUTE", "Choose another trip on the same route.");
        }
        tripMoves.lock(from, to);
    }

    private BookingDto.View start(UUID from, UUID hold, BigDecimal credit, BigDecimal percent, UUID tripId, BigDecimal price, String reason) {
        bookings.dropWaitingChange(from);
        var byAdmin = reason != null;
        var id = bookings.bookAgain(from, tripId, price, percent, byAdmin ? TIME_TO_PAY : null);
        changes.add(from, hold, id, credit, price, CurrentUser.id(), reason);
        var rest = price.subtract(credit);
        if (rest.signum() <= 0) {
            if (bookings.confirm(id) != Bookings.Confirmation.CONFIRMED) {
                throw new ApiException(HttpStatus.CONFLICT, "NOT_ENOUGH_SEATS", "The other trip does not have enough free seats any more.");
            }
        }
        var view = bookings.view(id);
        if (byAdmin) {
            record(hold == null ? "BOOKING_MOVED" : "TOKEN_USED", from, reason, Map.of("newBooking", view.reference(), "credit", credit, "price", price));
            if (rest.signum() > 0) {
                var trip = trips.summaries(List.of(tripId)).get(tripId);
                events.publishEvent(new MoveToPay(id, view.reference(), bookings.passengerOf(id), trip, rest, view.heldUntil()));
            }
        }
        return view;
    }

    private Trips trips(UUID bookingId, UUID tripId, BigDecimal value, LocalDate day) {
        var women = bookings.travellers(bookingId).stream().map(person -> Gender.FEMALE.name().equals(person.gender())).toList();
        var count = BigDecimal.valueOf(women.size());
        return new Trips(value, women.size(), tripMoves.laterTrips(tripId, day).stream().filter(trip -> trip.freeSeats() >= women.size())
                .filter(trip -> SeatChoice.tryChoose(women, SeatChoice.free(seats.ofTrip(trip.tripId()))).isPresent()).map(trip -> {
                    var price = trip.seatPrice().multiply(count);
                    return new ChangeDto.Trip(
                            trip.tripId(), trip.company(), trip.vehicle(), trip.departsAt(), trip.arrivesAt(), trip.freeSeats(), trip.seatPrice(), price,
                            price.subtract(value).max(BigDecimal.ZERO), value.subtract(price).max(BigDecimal.ZERO));
                }).toList());
    }

    // ---- holding a ticket

    /** Asking twice gives the same token. */
    Hold hold(UUID bookingId, String reason) {
        var earlier = changes.ofBooking(bookingId);
        if (earlier.isPresent()) {
            return changes.views(List.of(earlier.get())).getFirst();
        }
        var paid = bookings.paidSeats(bookingId);
        var settings = changes.settings();
        if (reason == null && !settings.hold()) {
            throw new ApiException(HttpStatus.CONFLICT, "HOLD_OFF", "Tickets cannot be held at the moment.");
        }
        if (!Instant.now().isBefore(Moves.before(paid.trip().departsAt(), settings.holdUntilHours()))) {
            throw new ApiException(HttpStatus.CONFLICT, "HOLD_TOO_LATE", "It is too late to hold this ticket.");
        }
        bookings.dropWaitingChange(bookingId);
        var ticket = changes.hold(bookingId, paid.passengerId(), paid.fare(), paid.percent(), settings, CurrentUser.id());
        bookings.endForHold(paid);
        events.publishEvent(new TicketHeld(bookingId, paid.reference(), paid.passengerId(), paid.trip(), ticket.token(), ticket.value(), ticket.validUntil()));
        if (reason != null) {
            record("TICKET_HELD", bookingId, reason, Map.of("value", ticket.value()));
        }
        return changes.views(List.of(ticket)).getFirst();
    }

    @Transactional(readOnly = true)
    List<Hold> own() {
        return changes.ofPassenger(CurrentUser.id());
    }

    @Transactional(readOnly = true)
    Trips tripsForToken(String token, LocalDate day, boolean admin) {
        var ticket = ticket(token, admin);
        return trips(ticket.bookingId(), ticket.tripId(), ticket.value(), day);
    }

    /** @return the new booking */
    BookingDto.View use(String token, UUID tripId, BigDecimal price, String reason) {
        var found = ticket(token, reason != null);
        lockTrips(found.tripId(), tripId);
        var ticket = changes.lock(found.id());
        usable(ticket);
        return start(ticket.bookingId(), ticket.id(), ticket.value(), ticket.refundPercent(), tripId, price, reason);
    }

    /** An admin pays out a token that nobody used, also after its time. */
    Hold refund(String token, boolean byPolicy, BigDecimal refund, String reason) {
        var ticket = changes.lock(ticket(token, true).id());
        if (!ticket.status().equals("HELD")) {
            throw ended();
        }
        var terms = byPolicy(ticket);
        if (byPolicy && refund.compareTo(terms) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "REFUND_CHANGED", "The refund is LKR " + terms + " now.");
        }
        if (refund.signum() < 0 || refund.compareTo(ticket.value()) > 0) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "REFUND_TOO_MUCH", "This is more than the passenger paid.");
        }
        bookings.dropWaitingChange(ticket.bookingId());
        changes.endHold(ticket.id(), HoldStatus.REFUNDED);
        bookings.holdPaidOut(ticket.bookingId(), refund);
        record("TOKEN_REFUNDED", ticket.bookingId(), reason, Map.of("refund", refund, "byPolicy", byPolicy));
        return changes.views(List.of(changes.lock(ticket.id()))).getFirst();
    }

    static BigDecimal byPolicy(Changes.Ticket ticket) {
        return ticket.value().multiply(ticket.refundPercent()).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    private Changes.Ticket ticket(String token, boolean admin) {
        return changes.byToken(token).filter(ticket -> admin || ticket.passengerId().equals(CurrentUser.id()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TOKEN_NOT_FOUND", "There is no such token in this account."));
    }

    private static void usable(Changes.Ticket ticket) {
        if (!ticket.status().equals("HELD")) {
            throw ended();
        }
        if (!ticket.usable()) {
            throw new ApiException(HttpStatus.CONFLICT, "TOKEN_EXPIRED", "This token is no longer valid.");
        }
    }

    private static ApiException ended() {
        return new ApiException(HttpStatus.CONFLICT, "TOKEN_USED", "This token was used already.");
    }

    private void record(String action, UUID booking, String reason, Map<String, Object> after) {
        var state = new java.util.LinkedHashMap<String, Object>(after);
        state.put("reason", reason);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "BOOKING", booking, null, state));
    }
}
