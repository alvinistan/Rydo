package app.marketplace.carsharing;

import app.marketplace.businessrules.BusinessRules;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.carsharing.domain.Negotiation;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Reads the admin settings for price offers. */
@Component
class CarOfferTerms {

    /** The settings that hold for one owner. */
    record Settings(boolean enabled, BigDecimal lowestPrice, BigDecimal lowestPercent, int maxCounterOffers, Duration timeToAnswer) {

        Negotiation.Terms on(Trip trip) {
            return new Negotiation.Terms(
                    enabled && trip.negotiable(), trip.seatPrice(), lowestPrice, lowestPercent, maxCounterOffers, timeToAnswer, trip.departsAt());
        }
    }

    private final BusinessRules rules;

    CarOfferTerms(BusinessRules rules) {
        this.rules = rules;
    }

    Settings of(UUID ownerId) {
        var rule = rules.current("CS_NEGOTIATION", ownerId, CarTripWriter.PRODUCT).value();
        var lowest = rules.current("CS_SEAT_PRICE", ownerId, CarTripWriter.PRODUCT).value().get("minimum");
        return new Settings(
                Boolean.TRUE.equals(rule.get("enabled")), lowest == null ? null : new BigDecimal(lowest.toString()), number(rule.get("lowestOfferPercent")),
                number(rule.get("maxCounterOffers")).intValue(), Duration.ofSeconds(number(rule.get("answerHours")).multiply(BigDecimal.valueOf(3600)).longValue()));
    }

    private static BigDecimal number(Object value) {
        return new BigDecimal(value.toString());
    }
}
