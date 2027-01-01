/** The one commission of each booking and its money trail through moves, differences and refunds. */
@ApplicationModule(allowedDependencies = {
    "common",
    "releases",
    "users",
    "owners",
    "bookings",
    "locations",
    "payments",
    "refunds",
    "businessrules"
})
package app.marketplace.commissions;

import org.springframework.modulith.ApplicationModule;
