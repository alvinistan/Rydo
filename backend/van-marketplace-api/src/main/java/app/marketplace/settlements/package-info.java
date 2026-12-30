/** Company payouts, driver pay and reconciliation. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "trips",
    "payments",
    "refunds",
    "commissions",
    "businessrules"
})
package app.marketplace.settlements;

import org.springframework.modulith.ApplicationModule;
