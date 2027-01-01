package app.marketplace.carsharing;

import app.marketplace.carsharing.CarMessageDto.Message;
import app.marketplace.carsharing.CarMessageDto.Talk;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.releases.PassengerReleases;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Lets the two people of a paid booking find each other. Nobody can write before the payment or after the trip. */
@Service
@Transactional
class CarMessages {

    private static final int MOST = 200;

    private record Booking(String reference, UUID tripId, UUID passengerId, boolean confirmed, boolean blocked) {}

    private record Person(String fullName, String phone) {}

    private final JdbcClient jdbc;
    private final CarSafety safety;
    private final CarTripRepository trips;
    private final Drivers drivers;
    private final PassengerReleases releases;
    private final ApplicationEventPublisher events;

    CarMessages(JdbcClient jdbc, CarSafety safety, CarTripRepository trips, Drivers drivers, PassengerReleases releases, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.safety = safety;
        this.trips = trips;
        this.drivers = drivers;
        this.releases = releases;
        this.events = events;
    }

    @Transactional(readOnly = true)
    Talk of(UUID bookingId) {
        var party = safety.party(bookingId);
        var booking = booking(bookingId);
        var trip = trips.find(booking.tripId()).orElseThrow();
        var underWay = booking.confirmed() && CarBookings.underWay(trip);
        // The same people as on the ticket and in the list of passengers.
        var other = party.owner() ? passenger(bookingId) : drivers.find(trip.driverId()).map(owner -> new Person(CarTripSearch.shortName(owner.fullName()), owner.phone())).orElseThrow();
        var shown = !party.owner() || releases.shown(PassengerReleases.Service.CAR_SHARING, trip.id());
        var messages = jdbc.sql("SELECT id, sender_id = ? AS mine, text, created_at AS at FROM cs_messages WHERE booking_id = ? ORDER BY id")
                .params(CurrentUser.id(), bookingId).query(Message.class).list();
        return new Talk(bookingId, booking.reference(), booking.tripId(), shown ? other.fullName() : null, shown && underWay ? other.phone() : null, underWay && !booking.blocked(), messages);
    }

    Talk send(UUID bookingId, String text) {
        var party = safety.party(bookingId);
        // Whoever was blocked reads the same as when the trip is over.
        if (!of(bookingId).open()) {
            throw new ApiException(HttpStatus.CONFLICT, "MESSAGES_CLOSED", "You cannot write to each other any more.");
        }
        jdbc.sql("SELECT 1 FROM cs_bookings WHERE id = ? FOR NO KEY UPDATE").param(bookingId).query(Integer.class).single();
        if (jdbc.sql("SELECT count(*) FROM cs_messages WHERE booking_id = ? AND sender_id = ?").params(bookingId, CurrentUser.id()).query(Integer.class).single() >= MOST) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_MANY_MESSAGES", "You have written very many messages. Please call.");
        }
        jdbc.sql("INSERT INTO cs_messages (booking_id, sender_id, text) VALUES (?, ?, ?)").params(bookingId, CurrentUser.id(), text.strip()).update();
        var trip = trips.find(party.tripId()).orElseThrow();
        // The owner opens the app to see who wrote and what.
        events.publishEvent(party.owner()
                ? new CarMessageSent(party.other(), false, bookingId, booking(bookingId).reference(), CarTripSearch.shortName(drivers.find(trip.driverId()).orElseThrow().fullName()), text.strip())
                : new CarMessageSent(party.other(), true, bookingId, booking(bookingId).reference(), null, null));
        return of(bookingId);
    }

    private Booking booking(UUID id) {
        return jdbc.sql("""
                SELECT b.reference, b.trip_id, b.passenger_id, b.status = 'CONFIRMED' AS confirmed, cs_blocked(b.passenger_id, o.user_id) AS blocked
                FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id WHERE b.id = ?
                """).param(id).query(Booking.class).single();
    }

    private Person passenger(UUID bookingId) {
        return jdbc.sql("SELECT full_name, phone FROM cs_booking_passengers WHERE booking_id = ? ORDER BY seat_no LIMIT 1").param(bookingId).query(Person.class).single();
    }
}
