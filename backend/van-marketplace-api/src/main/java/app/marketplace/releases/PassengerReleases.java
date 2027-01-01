package app.marketplace.releases;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.releases.ReleaseDto.Change;
import app.marketplace.releases.ReleaseDto.History;
import app.marketplace.releases.ReleaseDto.Released;
import app.marketplace.releases.ReleaseDto.Settings;
import app.marketplace.releases.ReleaseDto.SettingsInput;
import app.marketplace.releases.ReleaseDto.TripRow;
import app.marketplace.users.Accounts;
import io.swagger.v3.oas.annotations.media.Schema;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Owners and drivers see who travels only after a release, by an admin or some hours before the departure. Everything that
 * answers to an owner or a driver asks here first. A release belongs to one trip, so it also counts for who books later, and
 * not for who was moved to another trip.
 */
@org.springframework.stereotype.Service
@Transactional
public class PassengerReleases {

    @Schema(name = "TravelService", enumAsRef = true)
    public enum Service {
        VAN("trip_id", "trips", "trip_passenger_counts", "TRIP"),
        CAR_SHARING("cs_trip_id", "cs_trips", "cs_trip_passenger_counts", "CAR_TRIP");

        private final String column;
        private final String trips;
        private final String counts;
        private final String entity;

        Service(String column, String trips, String counts, String entity) {
            this.column = column;
            this.trips = trips;
            this.counts = counts;
            this.entity = entity;
        }
    }

    @Schema(name = "PassengerReleaseStatus", enumAsRef = true)
    public enum Status { NOT_RELEASED, SCHEDULED, MANUALLY_RELEASED, AUTOMATICALLY_RELEASED }

    enum Method { MANUAL, AUTOMATIC }

    private record Setting(boolean automatic, int hoursBefore, UUID changedBy, Instant changedAt) {

        Instant due(Instant departsAt) {
            return automatic ? departsAt.minus(Duration.ofHours(hoursBefore)) : null;
        }
    }

    private record Trip(
            UUID id, String reference, UUID ownerId, UUID originId, UUID destinationId, Instant departsAt, String status, Method method, Instant releasedAt,
            UUID releasedBy, int bookings, int seats, int passengers, int women, int men) {

        boolean ahead() {
            return status.equals("PUBLISHED") || status.equals("IN_PROGRESS");
        }
    }

    private static final int MOST = 200;
    /** A trip that nobody started or finished is not released long after it should have arrived. */
    private static final String STILL_RUNS = "t.status IN ('PUBLISHED','IN_PROGRESS') AND t.arrives_at > now() - interval '6 hours'";

    private final JdbcClient jdbc;
    private final Owners owners;
    private final Accounts accounts;
    private final Places places;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;

    PassengerReleases(
            JdbcClient jdbc, Owners owners, Accounts accounts, Places places, AuditRecorder audit, ApplicationEventPublisher events, PlatformTransactionManager transactions) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.accounts = accounts;
        this.places = places;
        this.audit = audit;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
    }

    // ---- for everything that an owner or a driver reads

    /** Those of these trips whose passengers the owner may see. Nobody sees them while the owner is suspended, or after the trip was cancelled. */
    @Transactional(readOnly = true)
    public Set<UUID> shown(Service service, Collection<UUID> trips) {
        if (trips.isEmpty()) {
            return Set.of();
        }
        return Set.copyOf(jdbc.sql("""
                SELECT t.id FROM %s t JOIN passenger_releases r ON r.%s = t.id JOIN owners o ON o.id = t.owner_id
                WHERE t.id IN (:ids) AND t.status <> 'CANCELLED' AND o.verification_status <> 'SUSPENDED' AND %s
                """.formatted(service.trips, service.column, service == Service.VAN ? "true" : """
                NOT EXISTS (SELECT 1 FROM cs_owner_profiles p WHERE p.owner_id = o.id AND p.status = 'SUSPENDED')
                  AND NOT EXISTS (SELECT 1 FROM drivers d WHERE d.id = t.driver_id AND d.account_status = 'SUSPENDED')""")).param("ids", trips).query(UUID.class).list());
    }

    @Transactional(readOnly = true)
    public boolean shown(Service service, UUID trip) {
        return !shown(service, List.of(trip)).isEmpty();
    }

    /** The same for the driver of a van. The caller has checked that this person drives the trip now. */
    @Transactional(readOnly = true)
    public boolean shownToDriver(UUID trip, UUID userId) {
        return shown(Service.VAN, trip)
                && jdbc.sql("SELECT NOT EXISTS (SELECT 1 FROM drivers WHERE user_id = ? AND account_status = 'SUSPENDED')").param(userId).query(Boolean.class).single();
    }

    /** The caller has checked that the trip belongs to the person who asks. */
    @Transactional(readOnly = true)
    public PassengerSummary summary(Service service, UUID trip, boolean shown) {
        var row = trips(service, "t.id = :id", Map.of("id", trip), "").getFirst();
        var setting = setting();
        return new PassengerSummary(
                status(row, setting), shown, due(row, setting), row.releasedAt(), row.bookings(), row.seats(), row.passengers(), row.women(), row.men(),
                row.passengers() - row.women() - row.men());
    }

    private static Status status(Trip trip, Setting setting) {
        if (trip.method() != null) {
            return trip.method() == Method.MANUAL ? Status.MANUALLY_RELEASED : Status.AUTOMATICALLY_RELEASED;
        }
        return trip.ahead() && setting.automatic() ? Status.SCHEDULED : Status.NOT_RELEASED;
    }

    private static Instant due(Trip trip, Setting setting) {
        return trip.method() == null && trip.ahead() ? setting.due(trip.departsAt()) : null;
    }

    // ---- releasing

    /** By an admin, before or instead of the automatic release. */
    List<TripRow> release(Service service, UUID id) {
        var trip = lock(service, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
        if (trip.method() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_RELEASED", "The passenger details of this trip are released already.");
        }
        if (!trip.ahead()) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_POSSIBLE", "Only a trip that is planned or on the road can be released.");
        }
        if (trip.bookings() == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "NO_PASSENGERS", "Nobody has booked this trip yet.");
        }
        if (!save(service, trip, Method.MANUAL, CurrentUser.id(), setting())) {
            throw new ApiException(HttpStatus.CONFLICT, "ALREADY_RELEASED", "The passenger details of this trip are released already.");
        }
        return rows(service, trips(service, "t.id = :id", Map.of("id", id), ""), setting());
    }

    /** Looks at the departure and the setting of this moment, so a trip that was postponed is released later. */
    @Scheduled(fixedDelay = 60_000, initialDelay = 45_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void releaseDue() {
        for (var service : Service.values()) {
            for (var id : due(service)) {
                transaction.executeWithoutResult(state -> lock(service, id).ifPresent(trip -> {
                    var setting = setting();
                    var due = setting.due(trip.departsAt());
                    if (trip.method() == null && trip.ahead() && trip.bookings() > 0 && due != null && !due.isAfter(Instant.now())) {
                        save(service, trip, Method.AUTOMATIC, null, setting);
                    }
                }));
            }
        }
    }

    private List<UUID> due(Service service) {
        var setting = setting();
        return !setting.automatic() ? List.of() : jdbc.sql("""
                SELECT t.id FROM %s t WHERE %s AND t.departs_at <= now() + make_interval(hours => :hours)
                  AND NOT EXISTS (SELECT 1 FROM passenger_releases r WHERE r.%s = t.id) AND EXISTS (SELECT 1 FROM %s b WHERE b.trip_id = t.id AND b.status = 'CONFIRMED')
                ORDER BY t.departs_at LIMIT 500
                """.formatted(service.trips, STILL_RUNS, service.column, service == Service.VAN ? "bookings" : "cs_bookings")).param("hours", setting.hoursBefore()).query(UUID.class).list();
    }

    /** One trip has one release, also when an admin and the clock are there at the same moment. */
    private boolean save(Service service, Trip trip, Method method, UUID by, Setting setting) {
        var due = setting.due(trip.departsAt());
        var saved = jdbc.sql("INSERT INTO passenger_releases (%s, method, released_by, scheduled_for) VALUES (:trip, :method, :by, :due) ON CONFLICT DO NOTHING".formatted(service.column))
                .param("trip", trip.id()).param("method", method.name()).param("by", by, java.sql.Types.OTHER)
                .param("due", due == null ? null : OffsetDateTime.ofInstant(due, ZoneOffset.UTC), java.sql.Types.TIMESTAMP_WITH_TIMEZONE).update();
        if (saved == 0) {
            return false;
        }
        audit.record(new AuditRecorder.Entry(by, by == null ? "SYSTEM" : "ADMIN", "PASSENGERS_RELEASED", service.entity, trip.id(), null, Map.of("method", method.name())));
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        var drivers = service == Service.CAR_SHARING ? List.<UUID>of() : jdbc.sql("""
                SELECT DISTINCT d.user_id FROM trip_assignments a JOIN drivers d ON d.id = a.driver_id
                WHERE a.trip_id = ? AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP') AND d.user_id IS NOT NULL AND d.account_status <> 'SUSPENDED'
                """).param(trip.id()).query(UUID.class).list();
        if (shown(service, trip.id())) {
            events.publishEvent(new PassengerDetailsReleased(
                    service, trip.id(), owners.find(trip.ownerId()).orElseThrow().userId(), drivers, names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                    trip.departsAt()));
        }
        return true;
    }

    // ---- the page of the admin

    /** Trips that have not ended, the next one first. */
    @Transactional(readOnly = true)
    List<TripRow> upcoming(Service service, boolean booked, String text) {
        var like = "%" + (text == null ? "" : text.strip().replaceAll("([\\\\%_])", "\\\\$1")) + "%";
        var rows = trips(service, STILL_RUNS + " AND (NOT :booked OR c.bookings > 0) AND (t.reference ILIKE :text OR o.display_name ILIKE :text)", Map.of("booked", booked, "text", like),
                "ORDER BY t.departs_at, t.id LIMIT " + MOST);
        return rows(service, rows, setting());
    }

    private List<TripRow> rows(Service service, List<Trip> trips, Setting setting) {
        var companies = owners.names(trips.stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var names = places.byId(trips.stream().flatMap(trip -> Stream.of(trip.originId(), trip.destinationId())).collect(Collectors.toSet()));
        var admins = accounts.names(trips.stream().map(Trip::releasedBy).filter(Objects::nonNull).collect(Collectors.toSet()));
        return trips.stream().map(trip -> new TripRow(
                service, trip.id(), trip.reference(), companies.get(trip.ownerId()), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                trip.departsAt(), trip.bookings(), trip.seats(), trip.passengers(), trip.women(), trip.men(), trip.passengers() - trip.women() - trip.men(),
                status(trip, setting), due(trip, setting), trip.releasedAt(), trip.releasedBy() == null ? null : admins.getOrDefault(trip.releasedBy(), ""))).toList();
    }

    @Transactional(readOnly = true)
    History history() {
        record Row(Service service, UUID tripId, String reference, UUID originId, UUID destinationId, Instant departsAt, Method method, Instant scheduledFor, Instant releasedAt, UUID releasedBy) {}
        var rows = jdbc.sql("""
                SELECT CASE WHEN r.trip_id IS NULL THEN 'CAR_SHARING' ELSE 'VAN' END AS service, coalesce(r.trip_id, r.cs_trip_id) AS trip_id, coalesce(t.reference, c.reference) AS reference,
                       coalesce(t.origin_id, c.origin_id) AS origin_id, coalesce(t.destination_id, c.destination_id) AS destination_id,
                       coalesce(t.departs_at, c.departs_at) AS departs_at, r.method, r.scheduled_for, r.released_at, r.released_by
                FROM passenger_releases r LEFT JOIN trips t ON t.id = r.trip_id LEFT JOIN cs_trips c ON c.id = r.cs_trip_id ORDER BY r.released_at DESC, r.id LIMIT ?
                """).param(MOST).query(Row.class).list();
        var changes = jdbc.sql("SELECT automatic, hours_before, changed_by, changed_at FROM passenger_release_settings WHERE changed_by IS NOT NULL ORDER BY id DESC LIMIT ?").param(MOST)
                .query(Setting.class).list();
        var admins = accounts.names(Stream.concat(rows.stream().map(Row::releasedBy), changes.stream().map(Setting::changedBy)).filter(Objects::nonNull).collect(Collectors.toSet()));
        var names = places.byId(rows.stream().flatMap(row -> Stream.of(row.originId(), row.destinationId())).collect(Collectors.toSet()));
        return new History(
                rows.stream().map(row -> new Released(
                        row.service(), row.tripId(), row.reference(), names.get(row.originId()).name(), names.get(row.destinationId()).name(), row.departsAt(),
                        row.method() == Method.MANUAL ? Status.MANUALLY_RELEASED : Status.AUTOMATICALLY_RELEASED, row.scheduledFor(), row.releasedAt(),
                        row.releasedBy() == null ? null : admins.getOrDefault(row.releasedBy(), ""))).toList(),
                changes.stream().map(one -> new Change(one.automatic(), one.hoursBefore(), one.changedAt(), admins.getOrDefault(one.changedBy(), ""))).toList());
    }

    @Transactional(readOnly = true)
    Settings settings() {
        var now = setting();
        return new Settings(now.automatic(), now.hoursBefore());
    }

    /** Counts at once for every trip that is not released yet. What is released stays released. */
    Settings change(SettingsInput in) {
        // One after the other, so that the log says what was there before.
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('passenger_release_settings'))").query(rows -> { });
        var before = setting();
        if (before.automatic() != in.automatic() || before.hoursBefore() != in.hoursBefore()) {
            var id = CurrentUser.id();
            jdbc.sql("INSERT INTO passenger_release_settings (automatic, hours_before, changed_by) VALUES (?, ?, ?)").params(in.automatic(), in.hoursBefore(), id).update();
            audit.record(new AuditRecorder.Entry(
                    id, "ADMIN", "CHANGE", "PASSENGER_RELEASE_SETTINGS", null, Map.of("automatic", before.automatic(), "hoursBefore", before.hoursBefore()),
                    Map.of("automatic", in.automatic(), "hoursBefore", in.hoursBefore())));
        }
        return settings();
    }

    // ---- reading

    private Setting setting() {
        return jdbc.sql("SELECT automatic, hours_before, changed_by, changed_at FROM passenger_release_settings ORDER BY id DESC LIMIT 1").query(Setting.class).single();
    }

    /** The trip cannot be cancelled or moved to another time before this transaction ends. */
    private java.util.Optional<Trip> lock(Service service, UUID id) {
        jdbc.sql("SELECT 1 FROM " + service.trips + " WHERE id = ? FOR SHARE").param(id).query(Integer.class).optional();
        return trips(service, "t.id = :id", Map.of("id", id), "").stream().findFirst();
    }

    private List<Trip> trips(Service service, String where, Map<String, ?> values, String end) {
        return jdbc.sql("""
                SELECT t.id, t.reference, t.owner_id, t.origin_id, t.destination_id, t.departs_at, t.status, r.method, r.released_at, r.released_by,
                       coalesce(c.bookings, 0) AS bookings, coalesce(c.seats, 0) AS seats, coalesce(c.passengers, 0) AS passengers, coalesce(c.women, 0) AS women, coalesce(c.men, 0) AS men
                FROM %s t JOIN owners o ON o.id = t.owner_id LEFT JOIN passenger_releases r ON r.%s = t.id LEFT JOIN LATERAL (SELECT * FROM %s x WHERE x.trip_id = t.id) c ON true
                WHERE %s %s
                """.formatted(service.trips, service.column, service.counts, where, end)).params(values).query(Trip.class).list();
    }
}
