package app.marketplace.drivers;

import java.util.UUID;

/** A driver no longer works for the company. Their vehicles need another one. */
public record DriverLeft(UUID driverId) {}
