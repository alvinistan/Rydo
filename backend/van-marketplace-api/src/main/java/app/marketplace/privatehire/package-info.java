/** Requests, quotes, extra charges and their approval. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "vehiclecatalog",
    "vehicles",
    "pricing",
    "trips",
    "bookings"
})
package app.marketplace.privatehire;

import org.springframework.modulith.ApplicationModule;
