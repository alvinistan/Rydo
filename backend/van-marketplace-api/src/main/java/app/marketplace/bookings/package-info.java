/** The booking transaction, booking states, moving customers to another trip and their answers. */
@ApplicationModule(allowedDependencies = {
    "common",
    "releases",
    "users",
    "owners",
    "locations",
    "trips",
    "inventory",
    "pricing",
    "businessrules"
})
package app.marketplace.bookings;

import org.springframework.modulith.ApplicationModule;
