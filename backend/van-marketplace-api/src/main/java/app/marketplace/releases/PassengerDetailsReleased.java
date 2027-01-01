package app.marketplace.releases;

import app.marketplace.locations.Places;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * The owner and the driver of a trip can see now who travels.
 *
 * @param driverUserIds empty for a shared car, which its owner drives
 */
public record PassengerDetailsReleased(
        PassengerReleases.Service service, UUID tripId, UUID ownerUserId, List<UUID> driverUserIds, Places.Name from, Places.Name to, Instant departsAt) {}
