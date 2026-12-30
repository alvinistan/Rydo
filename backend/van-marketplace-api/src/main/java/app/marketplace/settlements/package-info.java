/** Payout statements, bank transfers to owners and reconciliation. */
@ApplicationModule(allowedDependencies = {
    "common",
    "users",
    "owners",
    "payments",
    "refunds",
    "commissions",
    "businessrules"
})
package app.marketplace.settlements;

import org.springframework.modulith.ApplicationModule;
