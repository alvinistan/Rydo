/** Provider adapters, webhooks, cash records, the ledger. */
@ApplicationModule(allowedDependencies = {"common", "users", "owners", "bookings", "privatehire"})
package app.marketplace.payments;

import org.springframework.modulith.ApplicationModule;
