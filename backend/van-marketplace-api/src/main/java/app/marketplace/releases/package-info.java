/** Since when the owner and the driver of a trip may see who travels, and the numbers of passengers that they may always see. */
@ApplicationModule(allowedDependencies = {"common", "users", "owners", "locations"})
package app.marketplace.releases;

import org.springframework.modulith.ApplicationModule;
