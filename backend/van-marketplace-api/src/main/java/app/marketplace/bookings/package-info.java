/** The booking transaction, booking states and moving customers to another trip. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "trips",
    "inventory",
    "pricing",
    "businessrules"
})
package app.marketplace.bookings;

import org.springframework.modulith.ApplicationModule;
