package app.marketplace.drivers;

import io.swagger.v3.oas.annotations.media.Schema;

/** ASSIGNED and ON_TRIP come from trips, which do not exist yet. */
@Schema(name = "DriverState")
public enum DriverState { AVAILABLE, UNAVAILABLE, SUSPENDED, INACTIVE }
