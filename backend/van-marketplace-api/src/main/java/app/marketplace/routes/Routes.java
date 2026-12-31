package app.marketplace.routes;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.locations.Places.Place;
import app.marketplace.routes.RouteDto.RouteInput;
import app.marketplace.routes.RouteDto.RouteView;
import app.marketplace.routes.RouteDto.TravelView;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The usual route between two places. Each direction is its own route. */
@Service
@Transactional
public class Routes {

    public record Route(UUID id, UUID originId, UUID destinationId, int distanceM, int durationS, String distanceSource) {}

    private static final String SELECT =
            "SELECT id, origin_id, destination_id, distance_m, duration_s, distance_source FROM routes WHERE name = '' ";

    private final JdbcClient jdbc;
    private final Places places;
    private final RoadDistances roads;
    private final AuditRecorder audit;

    Routes(JdbcClient jdbc, Places places, RoadDistances roads, AuditRecorder audit) {
        this.jdbc = jdbc;
        this.places = places;
        this.roads = roads;
        this.audit = audit;
    }

    /** The saved route, or a new one with an estimated distance. */
    public Route between(UUID originId, UUID destinationId) {
        return saved(originId, destinationId).orElseGet(() -> {
            var road = estimate(originId, destinationId);
            jdbc.sql("""
                    INSERT INTO routes (origin_id, destination_id, distance_m, duration_s, distance_source) VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT (origin_id, destination_id, name) DO NOTHING
                    """).params(originId, destinationId, road.metres(), road.seconds(), road.source()).update();
            return saved(originId, destinationId).orElseThrow();
        });
    }

    @Transactional(readOnly = true)
    public int kilometresBetween(UUID originId, UUID destinationId) {
        return travel(originId, destinationId).distanceKm();
    }

    /** By estimate, also where a real distance is saved, so that several of them can be compared and added. */
    @Transactional(readOnly = true)
    public int estimatedMetres(UUID originId, UUID destinationId) {
        // Also a place that only one company uses.
        var both = places.byId(List.of(originId, destinationId));
        return roads.between(both.get(originId), both.get(destinationId)).metres();
    }

    /** The same answer without saving anything, because anybody may ask. */
    @Transactional(readOnly = true)
    TravelView travel(UUID originId, UUID destinationId) {
        return saved(originId, destinationId)
                .map(route -> new TravelView(kilometres(route.distanceM()), route.durationS() / 60, estimated(route)))
                .orElseGet(() -> {
                    var road = estimate(originId, destinationId);
                    return new TravelView(kilometres(road.metres()), road.seconds() / 60, road.source().equals("ESTIMATE"));
                });
    }

    @Transactional(readOnly = true)
    List<RouteView> list() {
        var routes = jdbc.sql(SELECT).query(Route.class).list();
        var names = places.byId(routes.stream().flatMap(r -> Stream.of(r.originId(), r.destinationId())).distinct().toList());
        return routes.stream().map(route -> view(route, names))
                .sorted(Comparator.comparing(RouteView::origin).thenComparing(RouteView::destination)).toList();
    }

    RouteView save(RouteInput in) {
        different(in.originId(), in.destinationId());
        places.usable(in.originId());
        places.usable(in.destinationId());
        var before = saved(in.originId(), in.destinationId());
        jdbc.sql("""
                INSERT INTO routes (origin_id, destination_id, distance_m, duration_s, distance_source) VALUES (?, ?, ?, ?, 'ADMIN')
                ON CONFLICT (origin_id, destination_id, name) DO UPDATE SET distance_m = excluded.distance_m,
                  duration_s = excluded.duration_s, distance_source = 'ADMIN', path = NULL, updated_at = now()
                """).params(in.originId(), in.destinationId(), in.distanceKm() * 1000, in.minutes() * 60).update();
        var after = saved(in.originId(), in.destinationId()).orElseThrow();
        audit.record(new AuditRecorder.Entry(
                CurrentUser.id(), "ADMIN", before.isEmpty() ? "CREATE" : "UPDATE", "ROUTE", after.id(), before.map(Routes::state).orElse(null), state(after)));
        return view(after, places.byId(List.of(in.originId(), in.destinationId())));
    }

    private Optional<Route> saved(UUID originId, UUID destinationId) {
        return jdbc.sql(SELECT + "AND origin_id = ? AND destination_id = ?").params(originId, destinationId).query(Route.class).optional();
    }

    private RoadDistances.Road estimate(UUID originId, UUID destinationId) {
        different(originId, destinationId);
        return roads.between(places.usable(originId), places.usable(destinationId));
    }

    private static void different(UUID originId, UUID destinationId) {
        if (originId.equals(destinationId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "SAME_PLACE", "Choose two different places.");
        }
    }

    private static RouteView view(Route r, Map<UUID, Place> names) {
        return new RouteView(
                r.id(), r.originId(), names.get(r.originId()).nameEn(), r.destinationId(), names.get(r.destinationId()).nameEn(),
                kilometres(r.distanceM()), r.durationS() / 60, estimated(r));
    }

    private static Map<String, Object> state(Route r) {
        return Map.of("distanceKm", kilometres(r.distanceM()), "minutes", r.durationS() / 60, "source", r.distanceSource());
    }

    private static boolean estimated(Route route) {
        return route.distanceSource().equals("ESTIMATE");
    }

    private static int kilometres(int metres) {
        return Math.round(metres / 1000f);
    }
}
