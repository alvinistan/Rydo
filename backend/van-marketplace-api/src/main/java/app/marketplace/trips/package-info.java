/** Trips, booking mode, the owner's timetable, search, start and completion. */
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
