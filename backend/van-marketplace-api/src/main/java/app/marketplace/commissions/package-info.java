/** Dividing each booking price between company and platform. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "bookings",
    "payments",
    "businessrules"
})
package app.marketplace.commissions;

import org.springframework.modulith.ApplicationModule;
