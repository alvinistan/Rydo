/** The one commission of each booking and its money trail through moves, differences and refunds. */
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
