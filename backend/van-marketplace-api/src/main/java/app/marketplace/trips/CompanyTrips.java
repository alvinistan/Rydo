package app.marketplace.trips;

import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import app.marketplace.trips.TripDto.DriverView;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.SeatsView;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripDto.VanChoice;
import app.marketplace.trips.TripDto.VehicleView;
import app.marketplace.trips.TripDto.View;
import app.marketplace.trips.TripRepository.Assignment;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.trips.TripWriter.Actor;
import app.marketplace.vehicles.TripVehicles;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What a company does with its trips. A draft reserves nothing. Putting it on sale reserves the van and the driver. */
@Service
@Transactional
class CompanyTrips {

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripWriter writer;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Seats seats;
    private final Pricing pricing;
    private final TripSeatPlans plans;
    private final ApplicationEventPublisher events;

    CompanyTrips(
            JdbcClient jdbc, TripRepository trips, TripWriter writer, Owners owners, Drivers drivers, TripVehicles vehicles, Places places, Seats seats,
            Pricing pricing, TripSeatPlans plans, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.seats = seats;
        this.pricing = pricing;
        this.plans = plans;
        this.events = events;
    }

    /** Trips of the last 90 days and all that are planned, in the order of departure. */
    @Transactional(readOnly = true)
    List<View> list() {
        return views(jdbc.sql(TripRepository.SELECT + "WHERE t.owner_id = ? AND t.departs_at > now() - interval '90 days'"
                        + " AND NOT (t.product_type = 'PRIVATE_HIRE' AND t.status = 'WITHDRAWN') ORDER BY t.departs_at")
                .param(owners.current().id()).query(Trip.class).list());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        return view(own(owners.current().id(), trips.find(id).orElseThrow(CompanyTrips::notFound)));
    }

    @Transactional(readOnly = true)
    List<VanChoice> vans(Instant departsAt, Instant arrivesAt) {
        return writer.vans(owners.current().id(), Product.RETURN_TRIP, departsAt, arrivesAt);
    }

    View create(TripInput in) {
        return get(writer.create(owners.currentForChange().id(), Product.RETURN_TRIP, null, in, Actor.current()));
    }

    View update(UUID id, TripInput in) {
        writer.change(ownDraft(owners.currentForChange().id(), id), in, Actor.current());
        return get(id);
    }

    View publish(UUID id, UUID driverId) {
        var owner = owners.currentForChange();
        var trip = ownDraft(owner.id(), id);
        writer.sell(owner, trip, driverId, Actor.current());
        tell(trip, driverId, true);
        return get(id);
    }

    /** Back to a draft, to change it. Only while nobody has booked. */
    View unpublish(UUID id) {
        var trip = own(owners.currentForChange().id(), id);
        if (trip.product() == Product.PRIVATE_HIRE || trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        writer.takeOff(trip, Status.DRAFT, "UNPUBLISH", "Taken off sale", null, Actor.current()).ifPresent(driver -> tell(trip, driver, false));
        return get(id);
    }

    /** @param refundPassengers the company knows that everybody who has booked gets the whole price back */
    View cancel(UUID id, String reason, boolean refundPassengers) {
        var trip = own(owners.currentForChange().id(), id);
        var count = seats.counts(List.of(id)).get(id);
        var sold = trip.status() == Status.PUBLISHED && count != null && count.booked() > 0;
        if (trip.product() == Product.PRIVATE_HIRE && !sold || trip.status() != Status.DRAFT && trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        if (sold && refundPassengers) {
            if (!trip.departsAt().isAfter(Instant.now())) {
                throw wrongStatus();
            }
            events.publishEvent(new TripCancelled(id));
            writer.closeEmpty(trip, reason, Actor.current()).ifPresent(driver -> tell(trip, driver, false));
            return get(id);
        }
        writer.takeOff(trip, Status.CANCELLED, "CANCEL", reason, reason, Actor.current()).ifPresent(driver -> tell(trip, driver, false));
        return get(id);
    }

    /** Which seats are for sale on this trip. The layout of the van stays as it is, and so do seats with a passenger. */
    SeatsView changeSeats(UUID id, Set<String> closed) {
        writer.changeSeats(own(owners.currentForChange().id(), id), closed, Actor.current());
        return seats(id);
    }

    @Transactional(readOnly = true)
    SeatsView seats(UUID id) {
        return plans.view(own(owners.current().id(), trips.find(id).orElseThrow(CompanyTrips::notFound)));
    }

    View replaceDriver(UUID id, UUID driverId, String reason) {
        var trip = own(owners.currentForChange().id(), id);
        if (trip.status() != Status.PUBLISHED) {
            throw wrongStatus();
        }
        var before = trips.assignments(List.of(id)).get(id);
        if (!before.driverId().equals(driverId)) {
            writer.replaceDriver(trip, before, driverId, reason, Actor.current());
            tell(trip, driverId, true);
            tell(trip, before.driverId(), false);
        }
        return get(id);
    }

    private void tell(Trip trip, UUID driverId, boolean assigned) {
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new TripDriverChanged(
                drivers.find(driverId).orElseThrow().userId(), assigned, 1, trip.id(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                trip.departsAt(), vehicles.byId(List.of(trip.vehicleId())).get(trip.vehicleId()).registrationNumber()));
    }

    private Trip ownDraft(UUID owner, UUID id) {
        var trip = own(owner, id);
        if (trip.status() != Status.DRAFT) {
            throw wrongStatus();
        }
        return trip;
    }

    private Trip own(UUID owner, UUID id) {
        return own(owner, trips.findForChange(id).orElseThrow(CompanyTrips::notFound));
    }

    private static Trip own(UUID owner, Trip trip) {
        if (!trip.ownerId().equals(owner)) {
            throw notFound();
        }
        return trip;
    }

    // ---- views

    private View view(Trip trip) {
        return views(List.of(trip)).getFirst();
    }

    private List<View> views(List<Trip> list) {
        var ids = list.stream().map(Trip::id).toList();
        var stops = trips.stops(ids);
        var assignments = trips.assignments(ids);
        var people = drivers.byId(assignments.values().stream().map(TripRepository.Assignment::driverId).collect(Collectors.toSet()));
        var vans = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(list.stream().flatMap(t -> List.of(t.originId(), t.destinationId()).stream()).collect(Collectors.toSet()));
        var counts = seats.counts(ids);
        var percent = list.stream().map(Trip::product).distinct()
                .collect(Collectors.toMap(product -> product, product -> pricing.commission(list.getFirst().ownerId(), product.name()).percent()));
        return list.stream().map(t -> {
            var van = vans.get(t.vehicleId());
            var assignment = assignments.get(t.id());
            var driver = assignment == null ? null : people.get(assignment.driverId());
            var count = counts.get(t.id());
            return new View(
                    t.id(), t.reference(), t.product(), t.status(), names.get(t.originId()).name(), names.get(t.destinationId()).name(), t.departsAt(),
                    t.arrivesAt(), stops.getOrDefault(t.id(), List.of()), new VehicleView(van.id(), van.registrationNumber(), van.title()),
                    driver == null ? null : new DriverView(driver.id(), driver.fullName(), driver.phone(), !assignment.status().equals("ASSIGNED")),
                    t.mode(), t.lockedMode(), t.seatPrice(), t.wholeVehiclePrice(), t.acceptsTransfers(), t.description(),
                    count == null ? t.openSeats() : count.total(), count == null ? 0 : count.booked(), count == null ? 0 : count.held(), t.passengerSeats(),
                    t.closedSeats(), t.ownSeats(), percent.get(t.product()),
                    TripRuns.startsFrom(t), t.startedAt(), t.completedAt());
        }).toList();
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
    }

    private static ApiException wrongStatus() {
        return new ApiException(HttpStatus.CONFLICT, "TRIP_STATUS_WRONG", "This is not possible in the present state of the trip.");
    }
}
