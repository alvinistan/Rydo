package app.marketplace.trips;

import java.util.UUID;

/** A trip on sale got another driver. Published inside the transaction that changes it. */
public record TripDriverReplaced(UUID tripId) {}
