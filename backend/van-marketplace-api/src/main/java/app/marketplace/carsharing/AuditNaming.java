package app.marketplace.carsharing;

import app.marketplace.common.audit.AuditNames;
import java.util.Set;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;

/** The names of these records in the audit log. */
@Configuration(value = "carsharingAuditNaming", proxyBeanMethods = false)
class AuditNaming {

    @Bean
    AuditNames carTripAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("CAR_TRIP"), "cs_trips r", "r.reference", "r.reference ILIKE :text");
    }

    @Bean
    AuditNames carBookingAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("CAR_BOOKING"), "cs_bookings r", "r.reference", "r.reference ILIKE :text");
    }

    @Bean
    AuditNames carReviewAuditNames(JdbcClient jdbc) {
        return new AuditNames(jdbc, Set.of("CAR_REVIEW"), "cs_reviews r JOIN cs_bookings b ON b.id = r.booking_id", "b.reference", "b.reference ILIKE :text");
    }
}
