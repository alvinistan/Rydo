package app.marketplace.trips;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.drivers.Drivers;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.trips.TripDto.Mode;
import app.marketplace.trips.TripDto.Product;
import app.marketplace.trips.TripDto.Status;
import app.marketplace.trips.TripDto.StopInput;
import app.marketplace.trips.TripDto.StopKind;
import app.marketplace.trips.TripDto.TripInput;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.trips.TripWriter.Actor;
import app.marketplace.trips.TripWriter.ServiceDay;
import app.marketplace.vehicles.TripVehicles;
import io.swagger.v3.oas.annotations.media.Schema;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The trips of recurring services. Each day is a trip of its own, with its own van, driver and seats. */
@Service
@Transactional
public class PlannedTrips {

    /** @param minutes after the departure */
    public record Stop(UUID placeId, boolean pickup, int minutes) {}

    /** What each day should look like. */
    public record Plan(
            UUID serviceId, UUID ownerId, UUID fromId, UUID toId, LocalTime leaves, int minutes, UUID vehicleId, BigDecimal seatPrice,
            boolean acceptsTransfers, List<Stop> stops) {}

    /** What stops a day from being sold. */
    @Schema(name = "ServiceDayProblem")
    public enum Problem { VAN_NOT_APPROVED, VAN_PAPERS_END, VAN_BUSY, NO_DRIVER, NO_SEATS }

    /**
     * @param asPlanned false when the trip still follows an earlier plan, for example because somebody has booked
     * @param problem   only without a trip on sale; empty when nothing stops it any more
     */
    public record Day(LocalDate date, UUID tripId, String status, int seats, int booked, boolean asPlanned, Problem problem) {}

    /** A day that got a trip or lost one, for the message to the driver. */
    public record Change(UUID tripId, UUID driverId, boolean assigned, UUID vehicleId, Instant departsAt) {}

    /** The day cannot be sold as planned. Whoever asks for the day rolls back what was done for it. */
    public static class DayNotPossible extends RuntimeException {

        DayNotPossible(Problem problem) {
            super(problem.name(), null, false, false);
        }
    }

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripWriter writer;
    private final Seats seats;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final ApplicationEventPublisher events;
    private final ZoneId zone;

    PlannedTrips(
            JdbcClient jdbc, TripRepository trips, TripWriter writer, Seats seats, Drivers drivers, TripVehicles vehicles, Places places,
            ApplicationEventPublisher events, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.seats = seats;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.events = events;
        this.zone = properties.timeZone();
    }

    /** Refuses a plan that no day could follow. */
    public void check(Plan plan) {
        writer.check(plan.ownerId(), input(plan, LocalDate.now(zone).plusDays(2), null));
    }

    /**
     * Makes one day follow the plan. Safe to repeat. Days with bookings, days the company cancelled and days it took off
     * sale itself stay as they are.
     *
     * @param runs   whether the service runs on this day
     * @param change also change a day that is already on sale; otherwise only missing days are filled
     */
    public List<Change> follow(Owner owner, Plan plan, LocalDate date, boolean runs, boolean change, boolean system) {
        var actor = new Actor(system ? owner.userId() : Actor.current().userId(), system);
        var departs = departure(plan, date);
        var trip = jdbc.sql(TripRepository.SELECT + "WHERE t.scheduled_service_id = ? AND t.service_date = ? FOR UPDATE")
                .params(plan.serviceId(), date).query(Trip.class).optional().orElse(null);
        var changes = new ArrayList<Change>();
        if (trip != null && trip.status() == Status.PUBLISHED) {
            var counts = seats.counts(List.of(trip.id())).get(trip.id());
            if (!trip.departsAt().isAfter(Instant.now()) || counts == null || !counts.untouched() || runs && (!change || follows(trip, plan))) {
                return List.of();
            }
            try {
                writer.takeOff(trip, runs ? Status.DRAFT : Status.WITHDRAWN, "PLAN_CHANGED", "Daily service changed", "Daily service changed", actor)
                        .ifPresent(driver -> changes.add(new Change(trip.id(), driver, false, trip.vehicleId(), trip.departsAt())));
            } catch (ApiException e) {
                // Somebody started to book in this moment.
                return List.of();
            }
        } else if (trip != null && (trip.status() != Status.WITHDRAWN || seats.counts(List.of(trip.id())).containsKey(trip.id()))) {
            // A withdrawn trip that still has its seats was booked once. It cannot start again.
            return List.of();
        }
        if (!runs || !departs.isAfter(Instant.now())) {
            return changes;
        }
        var driver = possible(plan, date);
        UUID id;
        if (trip == null) {
            id = writer.create(owner.id(), Product.SCHEDULED, new ServiceDay(plan.serviceId(), date), input(plan, date, null), actor);
        } else {
            id = trip.id();
            if (trip.status() == Status.WITHDRAWN) {
                writer.move(trip, Status.DRAFT, "PLAN_CHANGED", "Daily service changed", actor);
            }
            writer.change(trip, input(plan, date, writer.keepsOwnSeats(trip, plan.vehicleId()) ? Set.copyOf(trip.closedSeats()) : null), actor);
        }
        writer.sell(owner, trips.findForChange(id).orElseThrow(), driver, actor);
        changes.add(new Change(id, driver, true, plan.vehicleId(), departs));
        return changes;
    }

    /** Days that already have a trip, from today on. */
    @Transactional(readOnly = true)
    public List<LocalDate> dates(UUID serviceId) {
        return jdbc.sql("SELECT service_date FROM trips WHERE scheduled_service_id = ? AND departs_at > now() ORDER BY 1")
                .param(serviceId).query(LocalDate.class).list();
    }

    /** What is on sale on these days, and what is missing why. Withdrawn days show only if the service runs on them. */
    @Transactional(readOnly = true)
    public List<Day> days(Plan plan, List<LocalDate> running) {
        var found = jdbc.sql(TripRepository.SELECT + "WHERE t.scheduled_service_id = ? AND t.departs_at > now()").param(plan.serviceId())
                .query(Trip.class).list().stream().collect(Collectors.toMap(Trip::serviceDate, Function.identity()));
        var counts = seats.counts(found.values().stream().map(Trip::id).toList());
        return Stream.concat(running.stream(), found.keySet().stream()).distinct().sorted().flatMap(date -> {
            var trip = found.get(date);
            if (trip != null && trip.status() != Status.WITHDRAWN) {
                var count = counts.get(trip.id());
                return Stream.of(new Day(
                        date, trip.id(), trip.status().name(), count == null ? trip.openSeats() : count.total(), count == null ? 0 : count.booked(),
                        running.contains(date) && follows(trip, plan), null));
            }
            if (!running.contains(date) || !departure(plan, date).isAfter(Instant.now())) {
                return Stream.empty();
            }
            Problem problem = null;
            try {
                possible(plan, date);
            } catch (DayNotPossible e) {
                problem = Problem.valueOf(e.getMessage());
            }
            return Stream.of(new Day(date, null, null, 0, 0, true, problem));
        }).toList();
    }

    /** One message for each driver, not one for each day. */
    public void tell(Plan plan, Collection<Change> changes) {
        var names = places.byId(List.of(plan.fromId(), plan.toId()));
        var given = changes.stream().filter(Change::assigned).collect(Collectors.groupingBy(Change::driverId));
        var taken = changes.stream().filter(change -> !change.assigned() && !given.containsKey(change.driverId()))
                .collect(Collectors.groupingBy(Change::driverId));
        for (var group : List.of(given, taken)) {
            for (Map.Entry<UUID, List<Change>> entry : group.entrySet()) {
                var first = entry.getValue().stream().min(Comparator.comparing(Change::departsAt)).orElseThrow();
                events.publishEvent(new TripDriverChanged(
                        drivers.find(entry.getKey()).orElseThrow().userId(), first.assigned(), entry.getValue().size(), first.tripId(),
                        names.get(plan.fromId()).name(), names.get(plan.toId()).name(), first.departsAt(),
                        vehicles.byId(List.of(first.vehicleId())).get(first.vehicleId()).registrationNumber()));
            }
        }
    }

    /** The main driver of the van if free, otherwise a backup driver. */
    private UUID possible(Plan plan, LocalDate date) {
        var departs = departure(plan, date);
        var van = writer.vans(plan.ownerId(), Product.SCHEDULED, departs, departs.plus(Duration.ofMinutes(plan.minutes()))).stream()
                .filter(choice -> choice.id().equals(plan.vehicleId())).findFirst().orElseThrow(() -> new DayNotPossible(Problem.VAN_NOT_APPROVED));
        if (van.problem() != null) {
            throw new DayNotPossible(switch (van.problem()) {
                case NOT_APPROVED -> Problem.VAN_NOT_APPROVED;
                case PAPERS_END -> Problem.VAN_PAPERS_END;
                case BUSY -> Problem.VAN_BUSY;
                case NO_SEATS -> Problem.NO_SEATS;
            });
        }
        return van.drivers().stream().filter(driver -> driver.role() != null && driver.problem() == null).findFirst()
                .orElseThrow(() -> new DayNotPossible(Problem.NO_DRIVER)).id();
    }

    private boolean follows(Trip trip, Plan plan) {
        var in = input(plan, trip.serviceDate(), null);
        var stops = trips.stops(List.of(trip.id())).getOrDefault(trip.id(), List.of()).stream()
                .map(stop -> new StopInput(stop.place().id(), stop.kind(), stop.at())).toList();
        return trip.vehicleId().equals(in.vehicleId()) && trip.departsAt().equals(in.departsAt()) && trip.arrivesAt().equals(in.arrivesAt())
                && trip.mode() == in.mode() && trip.seatPrice() != null && trip.seatPrice().compareTo(in.seatPrice()) == 0
                && trip.acceptsTransfers() == in.acceptsTransfers() && stops.equals(TripWriter.stops(in));
    }

    private TripInput input(Plan plan, LocalDate date, Set<String> closedSeats) {
        var departs = departure(plan, date);
        return new TripInput(
                plan.fromId(), plan.toId(), departs, departs.plus(Duration.ofMinutes(plan.minutes())),
                plan.stops().stream().map(stop -> new StopInput(
                        stop.placeId(), stop.pickup() ? StopKind.PICKUP : StopKind.DROPOFF, departs.plus(Duration.ofMinutes(stop.minutes())))).toList(),
                plan.vehicleId(), Mode.SEAT_ONLY, plan.seatPrice(), null, plan.acceptsTransfers(), null, closedSeats);
    }

    private Instant departure(Plan plan, LocalDate date) {
        return date.atTime(plan.leaves()).atZone(zone).toInstant();
    }
}
