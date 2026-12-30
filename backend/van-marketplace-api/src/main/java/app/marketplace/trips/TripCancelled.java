package app.marketplace.trips;

import java.util.UUID;

/** The company cancels a trip that has passengers. Whoever has booked must get the money back in the same transaction. */
public record TripCancelled(UUID tripId) {}
