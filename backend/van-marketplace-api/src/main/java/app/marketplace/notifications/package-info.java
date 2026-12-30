/** Templates, delivery, in-app inbox. Uses other modules only for their event types. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "drivers",
    "vehicleverification",
    "trips",
    "bookings",
    "privatehire",
    "payments",
    "refunds",
    "settlements",
    "carsharing"
})
package app.marketplace.notifications;

import org.springframework.modulith.ApplicationModule;
