package app.marketplace.bookings;

import app.marketplace.bookings.ChangeDto.Hold;
import app.marketplace.bookings.ChangeDto.HoldStatus;
import app.marketplace.bookings.ChangeDto.Link;
import app.marketplace.businessrules.BusinessRules;
import app.marketplace.trips.TripSales;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.sql.Types;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** The records of bookings that took the place of earlier ones, and of tickets that wait for another date. */
@Component
class Changes {

    /** What an admin allows now. */
    record Settings(UUID ruleId, boolean move, BigDecimal moveUntilHours, boolean hold, BigDecimal holdUntilHours, int tokenMonths) {}

    /** @param fromReference the number of the earlier booking */
    record Change(UUID id, UUID fromBookingId, String fromReference, UUID holdId, UUID toBookingId, String toReference, BigDecimal credit, BigDecimal price, String status) {

        boolean waiting() {
            return status.equals("WAITING");
        }

        BigDecimal rest() {
            return price.subtract(credit).max(BigDecimal.ZERO);
        }
    }

    record Ticket(
            UUID id, UUID bookingId, String reference, UUID passengerId, UUID tripId, String token, BigDecimal value, BigDecimal refundPercent, Instant validUntil,
            String status, Instant createdAt, int seats) {

        boolean usable() {
            return status.equals("HELD") && validUntil.isAfter(Instant.now());
        }

        HoldStatus shown() {
            return status.equals("HELD") && !usable() ? HoldStatus.EXPIRED : HoldStatus.valueOf(status);
        }
    }

    private static final String LETTERS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

    private static final String CHANGE = """
            SELECT c.id, c.from_booking_id, f.reference AS from_reference, c.hold_id, c.to_booking_id, n.reference AS to_reference, c.credit, c.price, c.status
            FROM booking_changes c JOIN bookings f ON f.id = c.from_booking_id JOIN bookings n ON n.id = c.to_booking_id WHERE\s""";

    private static final String TICKET = """
            SELECT h.id, h.booking_id, b.reference, h.passenger_id, b.trip_id, h.token, h.value, h.refund_percent, h.valid_until, h.status, h.created_at,
              (SELECT count(*) FROM booking_passengers p WHERE p.booking_id = b.id)::int AS seats
            FROM ticket_holds h JOIN bookings b ON b.id = h.booking_id\s""";

    private final JdbcClient jdbc;
    private final BusinessRules rules;
    private final TripSales trips;
    private final SecureRandom random = new SecureRandom();

    Changes(JdbcClient jdbc, BusinessRules rules, TripSales trips) {
        this.jdbc = jdbc;
        this.rules = rules;
        this.trips = trips;
    }

    Settings settings() {
        var rule = rules.current("PASSENGER_CHANGES", null, null);
        var value = rule.value();
        return new Settings(
                rule.id(), (Boolean) value.get("moveAllowed"), number(value.get("moveUntilHours")), (Boolean) value.get("holdAllowed"), number(value.get("holdUntilHours")),
                number(value.get("tokenMonths")).intValueExact());
    }

    private static BigDecimal number(Object value) {
        return new BigDecimal(value.toString());
    }

    // ---- new bookings that take the place of others

    void add(UUID from, UUID hold, UUID to, BigDecimal credit, BigDecimal price, UUID actor, String reason) {
        jdbc.sql("""
                INSERT INTO booking_changes (kind, from_booking_id, hold_id, to_booking_id, credit, price, requested_by, requested_as, reason)
                VALUES (:kind, :from, :hold, :to, :credit, :price, :actor, :as, :reason)
                """).param("kind", hold == null ? "MOVE" : "TOKEN").param("from", from).param("hold", hold, Types.OTHER).param("to", to).param("credit", credit)
                .param("price", price).param("actor", actor).param("as", reason == null ? "CUSTOMER" : "ADMIN").param("reason", reason, Types.VARCHAR).update();
    }

    /** The change that made this booking, or nothing for a usual booking. */
    Optional<Change> of(UUID toBooking) {
        return jdbc.sql(CHANGE + "c.to_booking_id = ?").param(toBooking).query(Change.class).optional();
    }

    /** One that waits for a payment. */
    Optional<Change> waitingFrom(UUID fromBooking) {
        return jdbc.sql(CHANGE + "c.from_booking_id = ? AND c.status = 'WAITING'").param(fromBooking).query(Change.class).optional();
    }

    Map<UUID, Change> by(Collection<UUID> toBookings) {
        return toBookings.isEmpty() ? Map.of() : jdbc.sql(CHANGE + "c.to_booking_id IN (:ids)").param("ids", toBookings).query(Change.class).list().stream()
                .collect(Collectors.toMap(Change::toBookingId, Function.identity()));
    }

    /** What took the place of these bookings. */
    Map<UUID, Link> after(Collection<UUID> fromBookings) {
        return fromBookings.isEmpty() ? Map.of() : jdbc.sql(CHANGE + "c.from_booking_id IN (:ids) AND c.status = 'DONE'").param("ids", fromBookings).query(Change.class).list()
                .stream().collect(Collectors.toMap(Change::fromBookingId, change -> new Link(change.toBookingId(), change.toReference())));
    }

    void done(Change change) {
        end(change.toBookingId(), "DONE");
    }

    /** The new booking was not paid in time or given up. */
    void ended(UUID toBooking) {
        end(toBooking, "ENDED");
    }

    private void end(UUID toBooking, String status) {
        jdbc.sql("UPDATE booking_changes SET status = ?, ended_at = now() WHERE to_booking_id = ? AND status = 'WAITING'").params(status, toBooking).update();
    }

    // ---- held tickets

    Ticket hold(UUID booking, UUID passenger, BigDecimal value, BigDecimal refundPercent, Settings settings, UUID actor) {
        jdbc.sql("""
                INSERT INTO ticket_holds (booking_id, passenger_id, token, value, refund_percent, rule_id, valid_until, created_by)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """).params(booking, passenger, token(), value, refundPercent, settings.ruleId(),
                OffsetDateTime.now(ZoneOffset.UTC).plusMonths(settings.tokenMonths()), actor).update();
        return ofBooking(booking).orElseThrow();
    }

    private String token() {
        var text = random.ints(8, 0, LETTERS.length()).mapToObj(i -> String.valueOf(LETTERS.charAt(i))).collect(Collectors.joining());
        return "RH-" + text.substring(0, 4) + "-" + text.substring(4);
    }

    Optional<Ticket> ofBooking(UUID booking) {
        return jdbc.sql(TICKET + "WHERE h.booking_id = ?").param(booking).query(Ticket.class).optional();
    }

    Optional<Ticket> byToken(String token) {
        return jdbc.sql(TICKET + "WHERE h.token = upper(?)").param(token.strip()).query(Ticket.class).optional();
    }

    Ticket lock(UUID hold) {
        return jdbc.sql(TICKET + "WHERE h.id = ? FOR UPDATE OF h").param(hold).query(Ticket.class).single();
    }

    void endHold(UUID hold, HoldStatus status) {
        jdbc.sql("UPDATE ticket_holds SET status = ?, ended_at = now() WHERE id = ?").params(status.name(), hold).update();
    }

    List<Hold> ofPassenger(UUID passenger) {
        return views(jdbc.sql(TICKET + "WHERE h.passenger_id = ? ORDER BY h.created_at DESC").param(passenger).query(Ticket.class).list());
    }

    Map<UUID, Hold> holds(Collection<UUID> bookings) {
        return bookings.isEmpty() ? Map.of() : views(jdbc.sql(TICKET + "WHERE h.booking_id IN (:ids)").param("ids", bookings).query(Ticket.class).list()).stream()
                .collect(Collectors.toMap(hold -> hold.booking().id(), Function.identity()));
    }

    List<Ticket> newest(int most) {
        return jdbc.sql(TICKET + "ORDER BY h.status <> 'HELD', h.created_at DESC LIMIT ?").param(most).query(Ticket.class).list();
    }

    List<Hold> views(List<Ticket> tickets) {
        var found = trips.summaries(tickets.stream().map(Ticket::tripId).collect(Collectors.toSet()));
        var used = after(tickets.stream().map(Ticket::bookingId).toList());
        return tickets.stream().map(ticket -> {
            var trip = found.get(ticket.tripId());
            return new Hold(
                    ticket.token(), ticket.shown(), ticket.value(), ticket.validUntil(), ticket.createdAt(), ticket.seats(), trip.from(), trip.to(), trip.departsAt(),
                    new Link(ticket.bookingId(), ticket.reference()), used.get(ticket.bookingId()));
        }).toList();
    }
}
