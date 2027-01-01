package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.refunds.CarComplaintRefunded;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Writes down who pays for a refund after a complaint, and tells both sides. */
@Service
class CarComplaints {

    private record Booked(UUID tripId, String reference, UUID passengerId) {}

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarMoney money;
    private final Owners owners;
    private final Places places;
    private final ApplicationEventPublisher events;

    CarComplaints(JdbcClient jdbc, CarTripRepository trips, CarMoney money, Owners owners, Places places, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.money = money;
        this.owners = owners;
        this.places = places;
        this.events = events;
    }

    @EventListener
    @Transactional(propagation = Propagation.MANDATORY)
    public void on(CarComplaintRefunded event) {
        var booking = jdbc.sql("SELECT trip_id, reference, passenger_id FROM cs_bookings WHERE id = ?").param(event.csBookingId()).query(Booked.class).single();
        var trip = trips.find(booking.tripId()).orElseThrow();
        money.complained(event.csBookingId(), trip.ownerId(), event.refundId(), event.amount(), event.byOwner());
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new CarComplaintDecided(
                booking.reference(), booking.passengerId(), owners.find(trip.ownerId()).orElseThrow().userId(), names.get(trip.originId()).name(),
                names.get(trip.destinationId()).name(), trip.departsAt(), event.amount(), event.byOwner()));
    }
}
