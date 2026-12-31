/** Questions, problems on a trip, reports about people in shared cars, emergencies. */
@ApplicationModule(allowedDependencies = {"common", "users", "owners", "locations", "trips", "bookings", "refunds", "tracking", "carsharing"})
package app.marketplace.support;

import org.springframework.modulith.ApplicationModule;
