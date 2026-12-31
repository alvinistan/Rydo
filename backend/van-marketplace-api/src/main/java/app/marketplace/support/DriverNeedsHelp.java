package app.marketplace.support;

import app.marketplace.trips.TripSales;

/** A driver reported a problem on a trip. Published inside the transaction that saves it. */
public record DriverNeedsHelp(Topic topic, TripSales.Summary trip, String text) {

    public enum Topic { EMERGENCY, BREAKDOWN, LATE, ROAD_CLOSED, CANNOT_DRIVE, OTHER }
}
