package app.marketplace.routes;

import app.marketplace.locations.Places.Place;
import org.springframework.stereotype.Component;

/**
 * A rough value from the straight line, always marked as an estimate. Roads here are about 30% longer than the line, and
 * vans average about 50 km/h with stops: Colombo to Jaffna comes out near its real 400 km and 8 hours.
 */
@Component
class EstimatedRoadDistances implements RoadDistances {

    private static final double EARTH_METRES = 6_371_000;
    private static final double DETOUR = 1.3;
    private static final double METRES_PER_SECOND = 50 / 3.6;

    @Override
    public Road between(Place from, Place to) {
        var metres = Math.max(1000, Math.round(line(from, to) * DETOUR / 1000) * 1000);
        // Rounded to 5 minutes, so that nobody reads an exact time into it.
        var seconds = Math.max(300, Math.round(metres / METRES_PER_SECOND / 300) * 300);
        return new Road((int) metres, (int) seconds, "ESTIMATE");
    }

    private static double line(Place from, Place to) {
        double a = Math.toRadians(from.latitude());
        double b = Math.toRadians(to.latitude());
        double half = Math.pow(Math.sin((b - a) / 2), 2)
                + Math.cos(a) * Math.cos(b) * Math.pow(Math.sin(Math.toRadians(to.longitude() - from.longitude()) / 2), 2);
        return 2 * EARTH_METRES * Math.asin(Math.sqrt(half));
    }
}
