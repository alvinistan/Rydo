package app.marketplace.trips;

import java.util.UUID;

/** A trip is on the road now. Published inside the transaction that starts it. */
public record TripStarted(UUID tripId) {}
