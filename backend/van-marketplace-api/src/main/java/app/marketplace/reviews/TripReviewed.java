package app.marketplace.reviews;

import app.marketplace.trips.TripSales;

/** A passenger has rated the company of this trip. Without the passenger. */
public record TripReviewed(TripSales.Summary trip, int rating) {}
