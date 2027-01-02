/** Templates, delivery, in-app inbox. Uses other modules for their event types, and owners to find the account of a company. */
@ApplicationModule(allowedDependencies = {
    "common",
    "releases",
    "users",
    "owners",
    "drivers",
    "vehicleverification",
    "trips",
    "bookings",
    "reviews",
    "privatehire",
    "payments",
    "refunds",
    "settlements",
    "support",
    "carsharing"
})
package app.marketplace.notifications;

import org.springframework.modulith.ApplicationModule;
