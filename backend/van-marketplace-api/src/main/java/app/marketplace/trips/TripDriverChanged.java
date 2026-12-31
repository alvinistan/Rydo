package app.marketplace.trips;

import app.marketplace.locations.Places;
import java.time.Instant;
import java.util.UUID;

/**
 * A driver got trips, or they were taken away again.
 *
 * @param trips     more than one for a daily service
 * @param firstTripId the first of them
 * @param departsAt the first of them
 */
public record TripDriverChanged(
        UUID driverUserId, boolean assigned, int trips, UUID firstTripId, Places.Name from, Places.Name to, Instant departsAt, String vehicle) {

    /** For example "Colombo - Jaffna". Notifications may not use the module of places. */
    public String route(String language) {
        return route(from, to, language);
    }

    public static String route(Places.Name from, Places.Name to, String language) {
        return name(from, language) + " - " + name(to, language);
    }

    static String name(Places.Name place, String language) {
        var local = switch (language) {
            case "ta" -> place.nameTa();
            case "si" -> place.nameSi();
            default -> null;
        };
        return local == null ? place.nameEn() : local;
    }
}
