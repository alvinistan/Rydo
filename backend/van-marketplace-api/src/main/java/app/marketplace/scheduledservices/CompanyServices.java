package app.marketplace.scheduledservices;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.routes.Routes;
import app.marketplace.scheduledservices.ServiceDto.DayView;
import app.marketplace.scheduledservices.ServiceDto.NewService;
import app.marketplace.scheduledservices.ServiceDto.PlanInput;
import app.marketplace.scheduledservices.ServiceDto.Status;
import app.marketplace.scheduledservices.ServiceDto.StopInput;
import app.marketplace.scheduledservices.ServiceDto.StopView;
import app.marketplace.scheduledservices.ServiceDto.View;
import app.marketplace.trips.PlannedTrips;
import app.marketplace.trips.PlannedTrips.Change;
import app.marketplace.trips.PlannedTrips.DayNotPossible;
import app.marketplace.trips.PlannedTrips.Plan;
import app.marketplace.trips.PlannedTrips.Stop;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Recurring services. The service itself has no seats: its next days are trips of their own. Every day is written in a
 * transaction of its own, so that a day on which the van or the driver is not free does not stop the others.
 */
@Service
class CompanyServices {

    private static final Logger log = LoggerFactory.getLogger(CompanyServices.class);

    private record Row(
            UUID id, UUID ownerId, UUID originId, UUID destinationId, UUID vehicleId, LocalTime leaves, int minutes, String days, LocalDate startsOn,
            LocalDate endsOn, BigDecimal seatPrice, boolean acceptsTransfers, Status status) {

        List<Integer> weekdays() {
            return Arrays.stream(days.split(",")).map(Integer::valueOf).sorted().toList();
        }

        boolean runsOn(LocalDate date) {
            return status == Status.ACTIVE && !date.isBefore(startsOn) && (endsOn == null || !date.isAfter(endsOn))
                    && weekdays().contains(date.getDayOfWeek().getValue());
        }
    }

    private static final String SELECT = """
            SELECT s.id, s.owner_id, r.origin_id, r.destination_id, s.default_vehicle_id AS vehicle_id, s.departure_local_time AS leaves,
                   s.duration_minutes AS minutes, array_to_string(s.weekdays, ',') AS days, s.starts_on, s.ends_on, s.seat_price, s.accepts_transfers, s.status
            FROM scheduled_services s JOIN routes r ON r.id = s.route_id\s""";

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Places places;
    private final Routes routes;
    private final TripVehicles vehicles;
    private final PlannedTrips trips;
    private final AuditRecorder audit;
    private final TransactionTemplate transaction;
    private final ZoneId zone;
    private final int daysAhead;

    CompanyServices(
            JdbcClient jdbc, Owners owners, Places places, Routes routes, TripVehicles vehicles, PlannedTrips trips, AuditRecorder audit,
            PlatformTransactionManager transactions, MarketplaceProperties properties,
            @Value("${marketplace.scheduled-services.days-ahead}") int daysAhead) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.places = places;
        this.routes = routes;
        this.vehicles = vehicles;
        this.trips = trips;
        this.audit = audit;
        this.transaction = new TransactionTemplate(transactions);
        this.zone = properties.timeZone();
        this.daysAhead = daysAhead;
    }

    List<View> list() {
        return jdbc.sql(SELECT + "WHERE s.owner_id = ? ORDER BY s.created_at").param(owners.current().id()).query(Row.class).stream().map(this::view).toList();
    }

    View get(UUID id) {
        return view(own(owners.current(), id));
    }

    View create(NewService in) {
        var id = transaction.execute(state -> {
            var owner = approved();
            var values = values(owner, null, in.fromId(), in.toId(), in.plan());
            var created = jdbc.sql("""
                    INSERT INTO scheduled_services (owner_id, route_id, default_vehicle_id, departure_local_time, duration_minutes, weekdays, starts_on,
                      ends_on, seat_price, accepts_transfers, status)
                    VALUES (:owner, :route, :vehicle, :leaves, :minutes, :weekdays::smallint[], :starts, :ends, :price, :transfers, 'ACTIVE') RETURNING id
                    """).params(values).query(UUID.class).single();
            saveStops(created, in.plan().stops());
            log(created, "CREATE", state(in.plan()));
            return created;
        });
        follow(id, true, false);
        return get(id);
    }

    View update(UUID id, PlanInput in) {
        transaction.executeWithoutResult(state -> {
            var owner = approved();
            var row = forChange(id).filter(service -> service.ownerId().equals(owner.id())).orElseThrow(CompanyServices::notFound);
            jdbc.sql("""
                    UPDATE scheduled_services SET default_vehicle_id = :vehicle, departure_local_time = :leaves, duration_minutes = :minutes,
                      weekdays = :weekdays::smallint[], starts_on = :starts, ends_on = :ends, seat_price = :price, accepts_transfers = :transfers,
                      updated_at = now()
                    WHERE id = :id AND owner_id = :owner
                    """).params(values(owner, id, row.originId(), row.destinationId(), in)).param("id", id).update();
            jdbc.sql("DELETE FROM scheduled_service_stops WHERE service_id = ?").param(id).update();
            saveStops(id, in.stops());
            log(id, "UPDATE", state(in));
        });
        follow(id, true, false);
        return get(id);
    }

    View turn(UUID id, Status to) {
        transaction.executeWithoutResult(state -> {
            var owner = approved();
            var row = forChange(id).filter(service -> service.ownerId().equals(owner.id())).orElseThrow(CompanyServices::notFound);
            if (row.status() != to) {
                jdbc.sql("UPDATE scheduled_services SET status = ?, updated_at = now() WHERE id = ?").params(to.name(), id).update();
                log(id, to == Status.PAUSED ? "PAUSE" : "RESUME", null);
            }
        });
        follow(id, true, false);
        return get(id);
    }

    View generate(UUID id) {
        own(owners.currentForChange(), id);
        follow(id, false, false);
        return get(id);
    }

    /** Opens the next day, and days that were not possible before. Several servers may do this at the same time. */
    @Scheduled(fixedDelay = 3_600_000, initialDelay = 300_000)
    void fillAll() {
        for (var id : jdbc.sql("SELECT id FROM scheduled_services WHERE status = 'ACTIVE' AND (ends_on IS NULL OR ends_on >= ?)")
                .param(LocalDate.now(zone)).query(UUID.class).list()) {
            try {
                follow(id, false, true);
            } catch (RuntimeException e) {
                log.error("The trips of the daily service {} could not be written", id, e);
            }
        }
    }

    /** Brings all coming days in line with the plan. */
    private void follow(UUID id, boolean change, boolean system) {
        var today = LocalDate.now(zone);
        var dates = Stream.concat(today.datesUntil(today.plusDays(daysAhead + 1L)), trips.dates(id).stream()).distinct().sorted().toList();
        var changes = new ArrayList<Change>();
        for (var date : dates) {
            try {
                changes.addAll(transaction.execute(state -> {
                    // Waits for another change of the same service and then reads what it left.
                    var row = forChange(id).orElseThrow(CompanyServices::notFound);
                    var owner = owners.find(row.ownerId()).orElseThrow();
                    return owner.isVerified() ? trips.follow(owner, plan(row), date, row.runsOn(date), change, system) : List.<Change>of();
                }));
            } catch (DayNotPossible | ApiException e) {
                // The page of the service shows the reason, and the day is tried again every hour.
                log.debug("No trip of {} on {}: {}", id, date, e.getMessage());
            }
        }
        if (!changes.isEmpty()) {
            transaction.executeWithoutResult(state -> trips.tell(plan(find(id).orElseThrow()), changes));
        }
    }

    private Owner approved() {
        var owner = owners.currentForChange();
        if (!owner.isVerified()) {
            throw new ApiException(HttpStatus.CONFLICT, "COMPANY_NOT_VERIFIED", "Your company must be approved before it can sell trips.");
        }
        return owner;
    }

    private Map<String, Object> values(Owner owner, UUID id, UUID from, UUID to, PlanInput in) {
        if (in.endsOn() != null && (in.endsOn().isBefore(in.startsOn()) || in.endsOn().isBefore(LocalDate.now(zone)))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SERVICE_DATES_WRONG", "The last day is not before the first day and not in the past.");
        }
        var route = routes.between(from, to);
        var minutes = in.minutes() == null ? Math.max(1, route.durationS() / 60) : in.minutes();
        var leaves = LocalTime.parse(in.leaves());
        trips.check(new Plan(
                id, owner.id(), from, to, leaves, minutes, in.vehicleId(), in.seatPrice(), in.acceptsTransfers(),
                in.stops().stream().map(stop -> new Stop(places.usable(stop.placeId(), owner.id()).id(), stop.pickup(), stop.minutes())).toList()));
        var values = new HashMap<String, Object>();
        values.put("owner", owner.id());
        values.put("route", route.id());
        values.put("vehicle", in.vehicleId());
        values.put("leaves", leaves);
        values.put("minutes", minutes);
        values.put("weekdays", in.weekdays().stream().distinct().sorted().map(String::valueOf).collect(Collectors.joining(",", "{", "}")));
        values.put("starts", in.startsOn());
        values.put("ends", in.endsOn());
        values.put("price", in.seatPrice());
        values.put("transfers", in.acceptsTransfers());
        return values;
    }

    private void saveStops(UUID id, List<StopInput> stops) {
        for (int i = 0; i < stops.size(); i++) {
            var stop = stops.get(i);
            jdbc.sql("""
                    INSERT INTO scheduled_service_stops (service_id, stop_no, location_id, allows_pickup, allows_dropoff, after_minutes)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """).params(id, i + 1, stop.placeId(), stop.pickup(), !stop.pickup(), stop.minutes()).update();
        }
    }

    private Optional<Row> find(UUID id) {
        return jdbc.sql(SELECT + "WHERE s.id = ?").param(id).query(Row.class).optional();
    }

    private Optional<Row> forChange(UUID id) {
        return jdbc.sql(SELECT + "WHERE s.id = ? FOR UPDATE OF s").param(id).query(Row.class).optional();
    }

    private Row own(Owner owner, UUID id) {
        return find(id).filter(row -> row.ownerId().equals(owner.id())).orElseThrow(CompanyServices::notFound);
    }

    private Plan plan(Row row) {
        var stops = jdbc.sql("SELECT location_id AS place_id, allows_pickup AS pickup, after_minutes AS minutes FROM scheduled_service_stops WHERE service_id = ? ORDER BY stop_no")
                .param(row.id()).query(Stop.class).list();
        return new Plan(
                row.id(), row.ownerId(), row.originId(), row.destinationId(), row.leaves(), row.minutes(), row.vehicleId(), row.seatPrice(),
                row.acceptsTransfers(), stops);
    }

    private View view(Row row) {
        var plan = plan(row);
        var today = LocalDate.now(zone);
        var days = trips.days(plan, today.datesUntil(today.plusDays(daysAhead + 1L)).filter(row::runsOn).toList()).stream()
                .map(day -> new DayView(day.date(), day.tripId(), day.status(), day.seats(), day.booked(), day.asPlanned(), day.problem())).toList();
        var names = places.byId(Stream.concat(Stream.of(row.originId(), row.destinationId()), plan.stops().stream().map(Stop::placeId)).collect(Collectors.toSet()));
        return new View(
                row.id(), names.get(row.originId()).name(), names.get(row.destinationId()).name(), row.status(), row.weekdays(), row.startsOn(),
                row.endsOn(), row.leaves().toString(), row.minutes(), row.vehicleId(),
                vehicles.byId(List.of(row.vehicleId())).get(row.vehicleId()).registrationNumber(), row.seatPrice(), row.acceptsTransfers(),
                plan.stops().stream().map(stop -> new StopView(names.get(stop.placeId()).name(), stop.pickup(), stop.minutes())).toList(), days);
    }

    private static Map<String, ?> state(PlanInput in) {
        return Map.of(
                "weekdays", in.weekdays(), "leaves", in.leaves(), "seatPrice", in.seatPrice(), "vehicleId", in.vehicleId().toString(),
                "startsOn", in.startsOn().toString(), "endsOn", in.endsOn() == null ? "" : in.endsOn().toString());
    }

    private void log(UUID id, String action, Map<String, ?> after) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "SCHEDULED_SERVICE", id, null, after));
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "SERVICE_NOT_FOUND", "There is no such daily service.");
    }
}
