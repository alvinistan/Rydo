package app.marketplace.privatehire;

import app.marketplace.locations.Places;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Somebody asks for a van.
 *
 * @param ownerUserIds the companies with a van that is large enough
 */
public record HireAsked(UUID requestId, List<UUID> ownerUserIds, Places.Name from, Places.Name to, Instant departsAt, int passengers, Instant answerBy) {}
