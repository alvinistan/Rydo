package app.marketplace.tracking;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** For emergencies: the last place of a van, also when it stopped sending. */
@Service
public class LastPlaces {

    public record Place(double latitude, double longitude, Instant at) {}

    private final JdbcClient jdbc;

    LastPlaces(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Optional<Place> of(UUID tripId) {
        return jdbc.sql("""
                SELECT ST_Y(geo::geometry) AS latitude, ST_X(geo::geometry) AS longitude, recorded_at AS at
                FROM driver_locations WHERE trip_id = ? ORDER BY recorded_at DESC LIMIT 1
                """).param(tripId).query(Place.class).optional();
    }
}
