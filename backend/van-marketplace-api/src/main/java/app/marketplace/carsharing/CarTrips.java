package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripDto.CarChoice;
import app.marketplace.carsharing.CarTripDto.Choices;
import app.marketplace.carsharing.CarTripDto.NewTrip;
import app.marketplace.carsharing.CarTripDto.SeatView;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.TripInput;
import app.marketplace.carsharing.CarTripDto.View;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.vehicles.TripVehicles;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What car owners do with their trips. A draft reserves nothing. Publishing reserves the car and the driver. */
@Service
@Transactional
class CarTrips {

    /** The same as for vans. */
    private static final Duration EARLIEST = Duration.ofHours(1);

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTripWriter writer;
    private final CarBookings bookings;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    CarTrips(
            JdbcClient jdbc, CarTripRepository trips, CarTripWriter writer, CarBookings bookings, Owners owners, Drivers drivers, TripVehicles vehicles, Places places,
            AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.bookings = bookings;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.audit = audit;
        this.events = events;
    }

    /** Trips of the last 90 days and all that are planned, in the order of departure. */
    @Transactional(readOnly = true)
    List<View> list() {
        return owners.ofUser(CurrentUser.id()).map(owner -> views(jdbc.sql(
                        CarTripRepository.SELECT + "WHERE t.owner_id = ? AND t.departs_at > now() - interval '90 days' ORDER BY t.departs_at, t.id")
                .param(owner.id()).query(Trip.class).list())).orElse(List.of());
    }

    @Transactional(readOnly = true)
    View get(UUID id) {
        return views(List.of(own(owners.current().id(), trips.find(id).orElseThrow(CarTrips::notFound)))).getFirst();
    }

    /** The cars of the owner with what stops each from driving at this time. */
    @Transactional(readOnly = true)
    Choices choices(Instant departsAt, Instant arrivesAt) {
        if (!arrivesAt.isAfter(departsAt)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "TIMES_WRONG", "The arrival is after the departure.");
        }
        var owner = owners.current();
        var driver = CarOwners.self(drivers, owner).orElse(null);
        var limits = writer.limits(owner.id());
        return new Choices(
                vehicles.ofOwner(owner.id()).stream().map(car -> new CarChoice(
                        car.id(), car.registrationNumber(), car.title(), writer.mostSeats(car), writer.problem(owner, car, driver, departsAt, arrivesAt))).toList(),
                writer.commission(owner.id()), limits.detourKm(), limits.lowest(), limits.highest());
    }

    /** The trip and, when asked for, the way back. They are booked separately. */
    List<View> create(NewTrip in) {
        var owner = owners.currentForChange();
        var id = writer.create(owner, in.journey(), in.departsAt(), null, null);
        log(id, "CREATE");
        if (in.returnsAt() == null) {
            return List.of(get(id));
        }
        if (in.returnsAt().isBefore(in.departsAt().plusSeconds(in.journey().minutes() * 60L))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "RETURN_TOO_EARLY", "The way back starts after the arrival.");
        }
        var back = writer.create(owner, CarTripWriter.back(in.journey()), in.returnsAt(), null, id);
        log(back, "CREATE");
        return List.of(get(id), get(back));
    }

    View update(UUID id, TripInput in) {
        var trip = lock(id);
        require(trip.status() == Status.DRAFT);
        notPlanned(trip);
        if (trip.priceFixed() && in.journey().seatPrice().compareTo(trip.seatPrice()) != 0) {
            throw new ApiException(HttpStatus.CONFLICT, "CAR_TRIP_PRICE_FIXED", "The price of a trip that was on sale cannot change any more.");
        }
        writer.change(trip, in.journey(), in.departsAt());
        log(id, "UPDATE");
        return get(id);
    }

    View publish(UUID id) {
        var trip = lock(id);
        require(trip.status() == Status.DRAFT);
        writer.publish(trip);
        log(id, "PUBLISH");
        return get(id);
    }

    /** Back to a draft, to change it. Only while nobody has asked for a seat. */
    View unpublish(UUID id) {
        var trip = lock(id);
        require(trip.status() == Status.PUBLISHED);
        notPlanned(trip);
        if (trips.isAskedFor(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_HAS_BOOKINGS", "Passengers have already booked this trip.");
        }
        writer.move(trip, Status.DRAFT);
        log(id, "UNPUBLISH");
        return get(id);
    }

    /**
     * For a day of a weekly trip, this skips the day.
     *
     * @param refundPassengers the owner knows that everybody who has paid gets everything back
     */
    View cancel(UUID id, boolean refundPassengers) {
        var trip = lock(id);
        require(trip.status() == Status.DRAFT || trip.status() == Status.PUBLISHED);
        if (trip.bookedSeats() > 0 && !refundPassengers) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_HAS_PASSENGERS", "Somebody has paid for a seat on this trip.");
        }
        bookings.endAll(trip, CarBookingCancelled.By.OWNER);
        writer.move(trip, Status.CANCELLED);
        log(id, "CANCEL");
        return get(id);
    }

    /** Nobody can book or cancel any more. Whoever has not paid yet loses the seats. */
    View start(UUID id) {
        var trip = lock(id);
        require(trip.status() == Status.PUBLISHED);
        if (Instant.now().isBefore(startsFrom(trip))) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_EARLY_TO_START", "A trip can be started from one hour before its departure.");
        }
        if (trip.bookedSeats() == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_HAS_NO_PASSENGERS", "Nobody has paid for a seat on this trip.");
        }
        bookings.started(trip);
        writer.move(trip, Status.IN_PROGRESS);
        log(id, "START");
        return get(id);
    }

    /** The owner is paid only for a finished trip, so a trip that was forgotten can still be started and finished later. */
    View complete(UUID id, Set<UUID> absent) {
        var trip = lock(id);
        require(trip.status() == Status.IN_PROGRESS);
        if (Instant.now().isBefore(trip.departsAt())) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_EARLY_TO_FINISH", "A trip cannot be finished before its departure.");
        }
        writer.move(trip, Status.COMPLETED);
        bookings.finished(trip, absent);
        log(id, "COMPLETE");
        events.publishEvent(new CarTripCompleted(id));
        return get(id);
    }

    // ---- for the team

    /** Nobody can book any more. Whoever has booked keeps the seats. */
    void hide(UUID id, String reason) {
        var trip = trips.lock(id).orElseThrow(CarTrips::notFound);
        require(changeable(trip) && trip.status() == Status.PUBLISHED && trip.withdrawnReason() == null);
        withdraw(trip, reason);
        decided(trip, CarTripWithdrawn.Decision.OFF_SALE, "HIDE", reason);
    }

    void show(UUID id) {
        var trip = trips.lock(id).orElseThrow(CarTrips::notFound);
        require(changeable(trip) && trip.withdrawnReason() != null);
        jdbc.sql("DELETE FROM cs_withdrawn_trips WHERE trip_id = ?").param(id).update();
        decided(trip, CarTripWithdrawn.Decision.ON_SALE, "SHOW", null);
    }

    /** Also after the departure, for a trip that never started. Everybody gets everything back, and it does not count against the owner. */
    void stop(UUID id, String reason) {
        var trip = trips.lock(id).orElseThrow(CarTrips::notFound);
        require(trip.status() == Status.PUBLISHED);
        bookings.endAll(trip, CarBookingCancelled.By.TEAM);
        writer.move(trip, Status.CANCELLED, false);
        withdraw(trip, reason);
        decided(trip, CarTripWithdrawn.Decision.CANCELLED, "CANCEL", reason);
    }

    private void withdraw(Trip trip, String reason) {
        jdbc.sql("INSERT INTO cs_withdrawn_trips (trip_id, reason) VALUES (?, ?) ON CONFLICT (trip_id) DO UPDATE SET reason = EXCLUDED.reason").params(trip.id(), reason).update();
    }

    private void decided(Trip trip, CarTripWithdrawn.Decision decision, String action, String reason) {
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", action, "CAR_TRIP", trip.id(), Map.of("status", trip.status().name()), AuditRecorder.decided(decision.name(), reason)));
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        events.publishEvent(new CarTripWithdrawn(
                owners.find(trip.ownerId()).orElseThrow().userId(), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(), trip.departsAt(), decision, reason));
    }

    static Instant startsFrom(Trip trip) {
        return trip.departsAt().minus(EARLIEST);
    }

    View seats(UUID id, int seats) {
        var trip = lock(id);
        require(changeable(trip));
        writer.offer(trip, seats);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", "SEATS", "CAR_TRIP", id, Map.of("seats", trip.openSeats()), Map.of("seats", seats)));
        return get(id);
    }

    @Transactional(readOnly = true)
    List<SeatView> seatList(UUID id) {
        return trips.seats(own(owners.current().id(), trips.find(id).orElseThrow(CarTrips::notFound)).id());
    }

    List<SeatView> ladies(UUID id, Set<Integer> seatNos) {
        var trip = lock(id);
        require(changeable(trip));
        writer.ladies(trip, seatNos);
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", "SEATS", "CAR_TRIP", id, null, Map.of("ladiesSeats", seatNos.stream().sorted().toList())));
        return trips.seats(id);
    }

    private static boolean changeable(Trip trip) {
        return trip.status() == Status.DRAFT || trip.status() == Status.PUBLISHED && trip.departsAt().isAfter(Instant.now());
    }

    private Trip lock(UUID id) {
        return own(owners.currentForChange().id(), trips.lock(id).orElseThrow(CarTrips::notFound));
    }

    /** A trip of someone else looks the same as one that does not exist. */
    private static Trip own(UUID ownerId, Trip trip) {
        if (!trip.ownerId().equals(ownerId)) {
            throw notFound();
        }
        return trip;
    }

    private static void require(boolean possible) {
        if (!possible) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_STATUS_WRONG", "This is not possible in the present state of the trip.");
        }
    }

    private static void notPlanned(Trip trip) {
        if (trip.planId() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_IS_WEEKLY", "Change the weekly trip, or skip this day.");
        }
    }

    private void log(UUID id, String action) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "CAR_TRIP", id, null, null));
    }

    private List<View> views(List<Trip> list) {
        if (list.isEmpty()) {
            return List.of();
        }
        var stops = trips.stops(list.stream().map(Trip::id).toList());
        var cars = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(list.stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        var commission = writer.commission(list.getFirst().ownerId());
        return list.stream().map(t -> {
            var car = cars.get(t.vehicleId());
            return new View(
                    t.id(), t.reference(), t.status(), names.get(t.originId()).name(), names.get(t.destinationId()).name(), t.departsAt(), t.arrivesAt(),
                    stops.get(t.id()), car.id(), car.title(), car.registrationNumber(), t.openSeats(), t.sharedSeats(), t.bookedSeats(), t.heldSeats(), t.seatPrice(), t.priceFixed(),
                    t.detourKm(), t.bags(), t.bagKg(), t.wishes(), commission, t.planId(), t.returnOfId(),
                    t.status() == Status.DRAFT ? writer.problem(t) : null, startsFrom(t), t.startedAt(), t.completedAt(), t.withdrawnReason());
        }).toList();
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip.");
    }
}
