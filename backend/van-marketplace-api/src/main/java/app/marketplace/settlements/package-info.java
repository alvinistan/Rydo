/** Owner payouts and reconciliation. */
@ApplicationModule(allowedDependencies = {"common", "users", "owners", "payments", "refunds", "commissions"})
package app.marketplace.settlements;

import org.springframework.modulith.ApplicationModule;
