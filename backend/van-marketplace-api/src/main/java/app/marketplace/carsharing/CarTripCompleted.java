package app.marketplace.carsharing;

import java.util.UUID;

/** A shared car has arrived. Published inside the transaction that finishes the trip. Its owner can be paid from now on. */
public record CarTripCompleted(UUID tripId) {}
