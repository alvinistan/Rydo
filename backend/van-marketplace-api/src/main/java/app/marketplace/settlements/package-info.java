/** Payout statements, bank transfers to owners and reconciliation. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "payments",
    "refunds",
    "commissions",
    "businessrules",
    "carsharing"
})
package app.marketplace.settlements;

import org.springframework.modulith.ApplicationModule;
