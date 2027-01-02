package app.marketplace.trips;

/** A trip of tomorrow has sold few seats. Published again every hour until it leaves. */
public record FewBookings(TripSales.Summary trip, int booked, int seats) {}
