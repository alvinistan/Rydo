package app.marketplace.bookings;

import app.marketplace.trips.TripSales;
import java.util.UUID;

/** Something about the trip that a passenger with a confirmed booking should know. Published inside the transaction of the change. */
public record BookingNews(Kind kind, UUID bookingId, String reference, UUID passengerUserId, TripSales.Summary trip, TripSales.Stop pickup) {

    public enum Kind { STARTED, DRIVER_REPLACED, REMINDER }
}
