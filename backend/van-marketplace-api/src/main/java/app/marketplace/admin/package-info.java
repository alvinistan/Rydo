/** Dashboard figures, reports, settings. Writes always go through the owning module. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "locations",
    "owners",
    "drivers",
    "vehicles",
    "trips",
    "bookings",
    "payments",
    "refunds",
    "settlements",
    "support",
    "audit",
    "businessrules",
    "carsharing"
})
package app.marketplace.admin;

import org.springframework.modulith.ApplicationModule;
