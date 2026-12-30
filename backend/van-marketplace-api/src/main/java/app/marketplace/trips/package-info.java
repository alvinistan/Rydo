/** Trips, booking mode, trip drivers, the timetable of each van, search, start and completion. */
@ApplicationModule(allowedDependencies = {
    "common",
    "owners",
    "drivers",
    "vehicles",
    "locations",
    "routes",
    "pricing",
    "inventory"
})
package app.marketplace.trips;

import org.springframework.modulith.ApplicationModule;
