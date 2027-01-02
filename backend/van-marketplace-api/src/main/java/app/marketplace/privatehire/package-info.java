/** Requests, quotes, extra charges and their approval. */
@ApplicationModule(allowedDependencies = {
    "common",
    "businessrules",
    "users",
    "owners",
    "vehiclecatalog",
    "vehicles",
    "locations",
    "routes",
    "pricing",
    "trips",
    "bookings"
})
package app.marketplace.privatehire;

import org.springframework.modulith.ApplicationModule;
