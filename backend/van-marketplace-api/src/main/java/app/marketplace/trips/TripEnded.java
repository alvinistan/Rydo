package app.marketplace.trips;

import java.util.UUID;

/**
 * A trip is over for good. Published inside the transaction that ends it.
 *
 * @param driven true when the van has travelled, false when the trip was cancelled
 */
public record TripEnded(UUID tripId, boolean driven) {}
