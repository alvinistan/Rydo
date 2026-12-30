package app.marketplace.carsharing;

import app.marketplace.carsharing.CarTripDto.DayView;
import app.marketplace.carsharing.CarTripDto.Journey;
import app.marketplace.carsharing.CarTripDto.PlanInput;
import app.marketplace.carsharing.CarTripDto.PlanView;
import app.marketplace.carsharing.CarTripDto.Status;
import app.marketplace.carsharing.CarTripDto.StopInput;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.carsharing.CarTripWriter.PlanDay;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.vehicles.TripVehicles;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Consumer;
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
import tools.jackson.databind.json.JsonMapper;

/**
 * Journeys that repeat every week. The plan has no seats: each of its next days is a trip of its own. Every day is
 * written in transactions of its own, so that a day that cannot go on sale stays a draft and does not stop the others.
 */
@Service
class CarTripPlans {

    private static final Logger log = LoggerFactory.getLogger(CarTripPlans.class);

    private record Row(UUID id, UUID ownerId, String days, LocalTime leaves, LocalDate startsOn, LocalDate endsOn, String template, String status) {

        List<Integer> weekdays() {
            return Arrays.stream(days.split(",")).map(Integer::valueOf).sorted().toList();
        }

        boolean active() {
            return status.equals("ACTIVE");
        }

        boolean runsOn(LocalDate date) {
            return active() && !date.isBefore(startsOn) && (endsOn == null || !date.isAfter(endsOn)) && weekdays().contains(date.getDayOfWeek().getValue());
        }
    }

    private static final String SELECT = """
            SELECT p.id, p.owner_id, array_to_string(p.weekdays, ',') AS days, p.departure_local_time AS leaves, p.starts_on, p.ends_on,
                   p.template::text AS template, p.status FROM cs_trip_plans p\s""";

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTripWriter writer;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final AuditRecorder audit;
    private final JsonMapper json;
    private final TransactionTemplate transaction;
    private final ZoneId zone;
    private final int daysAhead;

    CarTripPlans(
            JdbcClient jdbc, CarTripRepository trips, CarTripWriter writer, Owners owners, Drivers drivers, TripVehicles vehicles, Places places,
            AuditRecorder audit, JsonMapper json, PlatformTransactionManager transactions, MarketplaceProperties properties,
            @Value("${marketplace.car-sharing.days-ahead}") int daysAhead) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.writer = writer;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.audit = audit;
        this.json = json;
        this.transaction = new TransactionTemplate(transactions);
        this.zone = properties.timeZone();
        this.daysAhead = daysAhead;
    }

    List<PlanView> list() {
        return owners.ofUser(CurrentUser.id()).map(owner -> jdbc.sql(SELECT + "WHERE p.owner_id = ? AND p.status <> 'ENDED' ORDER BY p.created_at")
                .param(owner.id()).query(Row.class).list().stream().map(this::view).toList()).orElse(List.of());
    }

    PlanView get(UUID id) {
        var owner = owners.current();
        return view(jdbc.sql(SELECT + "WHERE p.id = ?").param(id).query(Row.class).optional().filter(row -> row.ownerId().equals(owner.id()))
                .orElseThrow(CarTripPlans::notFound));
    }

    PlanView create(PlanInput in) {
        var id = transaction.execute(state -> {
            var owner = owners.currentForChange();
            var driver = CarOwners.self(drivers, owner).orElseThrow(() -> new ApiException(
                    HttpStatus.UNPROCESSABLE_CONTENT, "REGISTRATION_INCOMPLETE", "Send your details, licence, bank account and emergency contact first."));
            check(owner, in);
            var created = save(in, """
                    INSERT INTO cs_trip_plans (owner_id, driver_id, vehicle_id, origin_id, destination_id, weekdays, departure_local_time, duration, starts_on,
                      ends_on, template)
                    VALUES (:owner, :driver, :vehicle, :origin, :destination, :weekdays::smallint[], :leaves, make_interval(mins => :minutes), :starts, :ends,
                      :template::jsonb)
                    RETURNING id
                    """).param("owner", owner.id()).param("driver", driver.id()).query(UUID.class).single();
            log(created, "CREATE");
            return created;
        });
        follow(id, true);
        return get(id);
    }

    PlanView update(UUID id, PlanInput in) {
        change(id, "UPDATE", owner -> {
            check(owner, in);
            save(in, """
                    UPDATE cs_trip_plans SET vehicle_id = :vehicle, origin_id = :origin, destination_id = :destination, weekdays = :weekdays::smallint[],
                      departure_local_time = :leaves, duration = make_interval(mins => :minutes), starts_on = :starts, ends_on = :ends,
                      template = :template::jsonb WHERE id = :id
                    """).param("id", id).update();
        });
        return get(id);
    }

    /** Ends for good. Its coming days go off sale. */
    void end(UUID id) {
        change(id, "END", owner -> jdbc.sql("UPDATE cs_trip_plans SET status = 'ENDED' WHERE id = ?").param(id).update());
    }

    /** Writes the next day, and publishes days that were not possible before. Several servers may do this at the same time. */
    @Scheduled(fixedDelay = 3_600_000, initialDelay = 360_000)
    void fillAll() {
        for (var id : jdbc.sql("SELECT id FROM cs_trip_plans WHERE status = 'ACTIVE' AND (ends_on IS NULL OR ends_on >= ?)")
                .param(LocalDate.now(zone)).query(UUID.class).list()) {
            try {
                follow(id, false);
            } catch (RuntimeException e) {
                log.error("The trips of the weekly journey {} could not be written", id, e);
            }
        }
    }

    private void change(UUID id, String action, Consumer<Owner> work) {
        transaction.executeWithoutResult(state -> {
            var owner = owners.currentForChange();
            lock(id).filter(row -> row.ownerId().equals(owner.id()) && row.active()).orElseThrow(CarTripPlans::notFound);
            work.accept(owner);
            log(id, action);
        });
        follow(id, true);
    }

    /** @param change also change days that are already there; otherwise only fill what is missing */
    private void follow(UUID id, boolean change) {
        var today = LocalDate.now(zone);
        var there = jdbc.sql("SELECT service_date FROM cs_trips WHERE plan_id = ? AND service_date >= ?").params(id, today).query(LocalDate.class).list();
        for (var date : Stream.concat(today.datesUntil(today.plusDays(daysAhead + 1L)), there.stream()).distinct().sorted().toList()) {
            try {
                transaction.executeWithoutResult(state -> write(id, date, change));
                transaction.executeWithoutResult(state -> {
                    lock(id).orElseThrow();
                    trips.lock(id, date).filter(trip -> trip.status() == Status.DRAFT).ifPresent(writer::publish);
                });
            } catch (ApiException e) {
                // The page of the weekly trip shows the reason, and the day is tried again every hour.
                log.debug("No trip of {} on {}: {}", id, date, e.getMessage());
            }
        }
    }

    /** Leaves the day as a draft that follows the plan, or without a trip. Skipped days stay skipped. */
    private void write(UUID id, LocalDate date, boolean change) {
        // Waits for another change of the same plan and then reads what it left.
        var plan = lock(id).orElseThrow();
        var departs = date.atTime(plan.leaves()).atZone(zone).toInstant();
        var runs = plan.runsOn(date) && departs.isAfter(Instant.now());
        var trip = trips.lock(id, date).orElse(null);
        if (trip == null) {
            if (runs) {
                writer.create(owners.find(plan.ownerId()).orElseThrow(), journey(plan), departs, new PlanDay(id, date), null);
            }
            return;
        }
        var open = trip.status() == Status.DRAFT || trip.status() == Status.PUBLISHED && trip.departsAt().isAfter(Instant.now());
        // A day that somebody has booked stays as it was promised.
        if (!open || !change || trips.hasBookings(trip.id())) {
            return;
        }
        if (trip.status() == Status.PUBLISHED) {
            writer.move(trip, Status.DRAFT);
        }
        if (runs) {
            writer.change(trip, journey(plan), departs);
        } else {
            writer.remove(trip);
        }
    }

    private void check(Owner owner, PlanInput in) {
        if (in.endsOn() != null && (in.endsOn().isBefore(in.startsOn()) || in.endsOn().isBefore(LocalDate.now(zone)))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SERVICE_DATES_WRONG", "The last day is not before the first day and not in the past.");
        }
        writer.check(owner.id(), in.journey());
        Stream.concat(Stream.of(in.journey().fromId(), in.journey().toId()), in.journey().stops().stream().map(StopInput::placeId))
                .forEach(place -> places.usable(place, owner.id()));
    }

    private JdbcClient.StatementSpec save(PlanInput in, String sql) {
        return jdbc.sql(sql).param("vehicle", in.journey().vehicleId()).param("origin", in.journey().fromId()).param("destination", in.journey().toId())
                .param("weekdays", in.weekdays().stream().sorted().map(String::valueOf).collect(Collectors.joining(",", "{", "}")))
                .param("leaves", LocalTime.parse(in.leaves())).param("minutes", in.journey().minutes()).param("starts", in.startsOn())
                .param("ends", in.endsOn(), java.sql.Types.DATE).param("template", json.writeValueAsString(in.journey()));
    }

    private Optional<Row> lock(UUID id) {
        return jdbc.sql(SELECT + "WHERE p.id = ? FOR UPDATE").param(id).query(Row.class).optional();
    }

    private Journey journey(Row row) {
        return json.readValue(row.template(), Journey.class);
    }

    private PlanView view(Row row) {
        var journey = journey(row);
        var today = LocalDate.now(zone);
        Map<LocalDate, Trip> written = jdbc.sql(CarTripRepository.SELECT + "WHERE t.plan_id = ? AND t.service_date >= ?").params(row.id(), today)
                .query(Trip.class).list().stream().collect(Collectors.toMap(Trip::serviceDate, trip -> trip));
        var days = Stream.concat(today.datesUntil(today.plusDays(daysAhead + 1L)).filter(row::runsOn), written.keySet().stream()).distinct().sorted()
                .filter(date -> written.containsKey(date) || date.atTime(row.leaves()).atZone(zone).toInstant().isAfter(Instant.now()))
                .map(date -> {
                    var trip = written.get(date);
                    return trip == null ? new DayView(date, null, null, null, null, null)
                            : new DayView(date, trip.id(), trip.status(), trip.openSeats(), trip.bookedSeats(), trip.status() == Status.DRAFT ? writer.problem(trip) : null);
                }).toList();
        var names = places.byId(Stream.concat(Stream.of(journey.fromId(), journey.toId()), journey.stops().stream().map(StopInput::placeId)).toList());
        var car = vehicles.byId(List.of(journey.vehicleId())).get(journey.vehicleId());
        return new PlanView(
                row.id(), row.active(), journey, names.values().stream().map(Places.Place::name).toList(), car.title() + ", " + car.registrationNumber(),
                row.weekdays(), row.leaves().toString(), row.startsOn(), row.endsOn(), days);
    }

    private void log(UUID id, String action) {
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "OWNER", action, "CAR_TRIP_PLAN", id, null, null));
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "PLAN_NOT_FOUND", "There is no such weekly trip.");
    }
}
