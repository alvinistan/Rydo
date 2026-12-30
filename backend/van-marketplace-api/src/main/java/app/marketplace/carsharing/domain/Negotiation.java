package app.marketplace.carsharing.domain;

import app.marketplace.common.error.ApiException;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import org.springframework.http.HttpStatus;

/**
 * One price negotiation. Each move returns the next state, or fails with a code that the apps translate.
 * cs_take_step() in the database repeats these rules and decides when two answers arrive together.
 *
 * @param validUntil until when the open question can be answered, or the agreed price can be booked
 */
public record Negotiation(Status status, BigDecimal seatPrice, int counterOffers, Instant validUntil) {

    /** SENT waits for the owner, COUNTERED for the passenger. The others are final, except that ACCEPTED can be withdrawn. */
    public enum Status { SENT, COUNTERED, ACCEPTED, REFUSED, WITHDRAWN }

    public enum Side { PASSENGER, OWNER }

    /**
     * What applies to this trip now.
     *
     * @param askedPrice the seat price of the trip, which no offer exceeds
     * @param lowestPrice the lowest seat price that an admin allows, or null
     * @param lowestOfferPercent the lowest offer as a percentage of the asked price
     */
    public record Terms(
            boolean enabled,
            BigDecimal askedPrice,
            BigDecimal lowestPrice,
            BigDecimal lowestOfferPercent,
            int maxCounterOffers,
            Duration timeToAnswer,
            Instant departure) {

        private void checkPrice(BigDecimal price) {
            if (!enabled) {
                throw refused("NEGOTIATION_CLOSED", "This trip has a fixed price.");
            }
            var lowest = askedPrice.multiply(lowestOfferPercent).movePointLeft(2);
            if (lowestPrice != null) {
                lowest = lowest.max(lowestPrice);
            }
            if (price.signum() <= 0 || price.compareTo(askedPrice) > 0 || price.compareTo(lowest) < 0) {
                throw refused("OFFER_OUT_OF_RANGE", "The offer must be between " + lowest.stripTrailingZeros().toPlainString()
                        + " and " + askedPrice.stripTrailingZeros().toPlainString() + ".");
            }
        }

        private Instant deadline(Instant now) {
            if (!now.isBefore(departure)) {
                throw refused("TRIP_NOT_ON_SALE", "This trip has already left.");
            }
            var end = now.plus(timeToAnswer);
            return end.isBefore(departure) ? end : departure;
        }
    }

    public static Negotiation open(BigDecimal price, Terms terms, Instant now) {
        terms.checkPrice(price);
        return new Negotiation(Status.SENT, price, 0, terms.deadline(now));
    }

    public Negotiation counter(Side side, BigDecimal price, Terms terms, Instant now) {
        checkTurn(side, now);
        terms.checkPrice(price);
        if (counterOffers >= terms.maxCounterOffers()) {
            throw refused("NO_MORE_COUNTER_OFFERS", "You can only accept or refuse now.");
        }
        return new Negotiation(side == Side.OWNER ? Status.COUNTERED : Status.SENT, price, counterOffers + 1, terms.deadline(now));
    }

    public Negotiation accept(Side side, Terms terms, Instant now) {
        checkTurn(side, now);
        return new Negotiation(Status.ACCEPTED, seatPrice, counterOffers, terms.deadline(now));
    }

    public Negotiation refuse(Side side, Instant now) {
        checkTurn(side, now);
        return new Negotiation(Status.REFUSED, seatPrice, counterOffers, validUntil);
    }

    /** Only the passenger withdraws, and only until the agreed price is booked. */
    public Negotiation withdraw() {
        if (status == Status.REFUSED || status == Status.WITHDRAWN) {
            throw refused("OFFER_CLOSED", "This offer is already closed.");
        }
        return new Negotiation(Status.WITHDRAWN, seatPrice, counterOffers, validUntil);
    }

    private void checkTurn(Side side, Instant now) {
        var waitsFor = switch (status) {
            case SENT -> Side.OWNER;
            case COUNTERED -> Side.PASSENGER;
            default -> throw refused("OFFER_CLOSED", "This offer is already closed.");
        };
        if (side != waitsFor) {
            throw refused("NOT_YOUR_TURN", "The other side has to answer first.");
        }
        if (!now.isBefore(validUntil)) {
            throw refused("OFFER_EXPIRED", "The time to answer has passed.");
        }
    }

    private static ApiException refused(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
