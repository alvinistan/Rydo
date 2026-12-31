package app.marketplace.tracking;

import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * Where a van should be by its timetable. The way is taken as the lines between the stops, which needs no map provider. It becomes more
 * exact with every stop that a company adds.
 */
public final class Timetable {

    public record Stop(double latitude, double longitude, Instant at) {}

    private Timetable() {}

    /** When the van should pass the point of its way that is nearest to this place. */
    public static Instant plannedAt(List<Stop> stops, double latitude, double longitude) {
        var best = Double.MAX_VALUE;
        var planned = stops.getFirst().at();
        // Degrees of longitude are shorter than those of latitude.
        var width = Math.cos(Math.toRadians(latitude));
        for (var i = 0; i + 1 < stops.size(); i++) {
            var a = stops.get(i);
            var b = stops.get(i + 1);
            var dx = (b.longitude() - a.longitude()) * width;
            var dy = b.latitude() - a.latitude();
            var x = (longitude - a.longitude()) * width;
            var y = latitude - a.latitude();
            var length = dx * dx + dy * dy;
            var part = length == 0 ? 0 : Math.clamp((x * dx + y * dy) / length, 0, 1);
            var off = Math.hypot(x - part * dx, y - part * dy);
            if (off < best) {
                best = off;
                planned = a.at().plusMillis(Math.round(part * Duration.between(a.at(), b.at()).toMillis()));
            }
        }
        return planned;
    }
}
