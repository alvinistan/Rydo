/**
 * The whole Car Sharing service: approvals, trips, offers, seats, bookings, money lines, tracking, reviews and
 * safety. It shares people, vehicles, payments and settings with the van services, but no trips or bookings.
 */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "drivers",
    "vehicles",
    "vehiclecatalog",
    "businessrules",
    "locations",
    "routes",
    "payments",
    "pricing",
    "refunds",
    "tracking"
})
package app.marketplace.carsharing;

import org.springframework.modulith.ApplicationModule;
