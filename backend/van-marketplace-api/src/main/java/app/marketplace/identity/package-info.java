/** OTP, login, tokens, roles. No other module calls it. */
@ApplicationModule(allowedDependencies = {"common", "users", "notifications"})
package app.marketplace.identity;

import org.springframework.modulith.ApplicationModule;
