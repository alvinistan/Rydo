package app.marketplace.locations;

import app.marketplace.locations.PlaceDto.PlaceView;
import java.util.List;
import java.util.Locale;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Search for passengers. Stops of companies are left out: people see those on the trips that use them. */
@Service
@Transactional(readOnly = true)
class PlaceSearch {

    private static final int LIMIT = 10;
    private static final int NEARBY_METRES = 30_000;
    private static final String PUBLIC = "WHERE l.geo IS NOT NULL AND l.active AND l.owner_id IS NULL ";

    private final JdbcClient jdbc;

    PlaceSearch(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** By name in any of the three languages. Small spelling mistakes are forgiven. */
    List<PlaceView> byName(String words) {
        var asked = words == null ? "" : words.strip().toLowerCase(Locale.ROOT);
        if (asked.isEmpty()) {
            return views(jdbc.sql(Places.SELECT + PUBLIC + "AND l.featured ORDER BY l.name_en LIMIT " + LIMIT));
        }
        // position() and not LIKE, because % and _ are ordinary characters here.
        return views(jdbc.sql(Places.SELECT + PUBLIC + """
                AND (position(:words IN l.search_text) > 0 OR word_similarity(:words, l.search_text) >= 0.5)
                ORDER BY CASE WHEN :words IN (lower(l.name_en), l.name_ta, l.name_si) THEN 0
                              WHEN starts_with(lower(l.name_en), :words) OR starts_with(l.name_ta, :words) OR starts_with(l.name_si, :words) THEN 1
                              WHEN position(' ' || :words IN ' ' || l.search_text) > 0 THEN 2
                              WHEN position(:words IN l.search_text) > 0 THEN 3 ELSE 4 END,
                         l.featured DESC, l.location_type <> 'TOWN', word_similarity(:words, l.search_text) DESC, l.name_en
                LIMIT\s""" + LIMIT).param("words", asked));
    }

    List<PlaceView> near(double latitude, double longitude) {
        return views(jdbc.sql(Places.SELECT + PUBLIC + """
                AND ST_DWithin(l.geo, ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography, :metres)
                ORDER BY l.geo <-> ST_SetSRID(ST_MakePoint(:longitude, :latitude), 4326)::geography LIMIT\s""" + LIMIT)
                .param("longitude", longitude).param("latitude", latitude).param("metres", NEARBY_METRES));
    }

    private static List<PlaceView> views(JdbcClient.StatementSpec query) {
        return query.query(Places.Place.class).list().stream().map(PlaceView::of).toList();
    }
}
