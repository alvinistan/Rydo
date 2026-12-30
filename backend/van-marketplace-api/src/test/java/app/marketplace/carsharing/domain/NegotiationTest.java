package app.marketplace.carsharing.domain;

import static app.marketplace.carsharing.domain.Negotiation.Side.OWNER;
import static app.marketplace.carsharing.domain.Negotiation.Side.PASSENGER;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import app.marketplace.carsharing.domain.Negotiation.Status;
import app.marketplace.common.error.ApiException;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.Test;

class NegotiationTest {

    private static final Instant NOW = Instant.parse("2027-03-01T06:00:00Z");
    private static final Instant DEPARTURE = NOW.plus(Duration.ofDays(3));
    private static final Negotiation.Terms TERMS = terms(true, "4500", DEPARTURE);

    private static Negotiation.Terms terms(boolean enabled, String asked, Instant departure) {
        return new Negotiation.Terms(enabled, new BigDecimal(asked), new BigDecimal("500"), new BigDecimal("70"), 3, Duration.ofHours(12), departure);
    }

    private static BigDecimal lkr(String amount) {
        return new BigDecimal(amount);
    }

    private static void refused(String code, ThrowingCallable move) {
        assertThatThrownBy(move).isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo(code));
    }

    @Test
    void ownerCountersAndPassengerAccepts() {
        var agreed = Negotiation.open(lkr("3500"), TERMS, NOW).counter(OWNER, lkr("4000"), TERMS, NOW).accept(PASSENGER, TERMS, NOW);
        assertThat(agreed.status()).isEqualTo(Status.ACCEPTED);
        assertThat(agreed.seatPrice()).isEqualByComparingTo("4000");
        assertThat(agreed.validUntil()).isEqualTo(NOW.plus(Duration.ofHours(12)));
    }

    @Test
    void ownerRefuses() {
        var offer = Negotiation.open(lkr("3500"), TERMS, NOW).refuse(OWNER, NOW);
        assertThat(offer.status()).isEqualTo(Status.REFUSED);
        refused("OFFER_CLOSED", () -> offer.accept(OWNER, TERMS, NOW));
        refused("OFFER_CLOSED", offer::withdraw);
    }

    @Test
    void sidesTakeTurns() {
        var sent = Negotiation.open(lkr("3500"), TERMS, NOW);
        refused("NOT_YOUR_TURN", () -> sent.accept(PASSENGER, TERMS, NOW));
        refused("NOT_YOUR_TURN", () -> sent.counter(OWNER, lkr("4000"), TERMS, NOW).refuse(OWNER, NOW));
    }

    @Test
    void withoutLimitsAnyLowerPriceIsAnOffer() {
        var free = new Negotiation.Terms(true, lkr("4500"), null, BigDecimal.ZERO, 3, Duration.ofHours(12), DEPARTURE);
        assertThat(Negotiation.open(lkr("1"), free, NOW).status()).isEqualTo(Status.SENT);
        refused("OFFER_OUT_OF_RANGE", () -> Negotiation.open(lkr("0"), free, NOW));
        refused("OFFER_OUT_OF_RANGE", () -> Negotiation.open(lkr("4501"), free, NOW));
    }

    @Test
    void offersStayInRange() {
        assertThat(Negotiation.open(lkr("3150"), TERMS, NOW).status()).isEqualTo(Status.SENT);
        refused("OFFER_OUT_OF_RANGE", () -> Negotiation.open(lkr("3149.99"), TERMS, NOW));
        refused("OFFER_OUT_OF_RANGE", () -> Negotiation.open(lkr("4500.01"), TERMS, NOW));
        refused("OFFER_OUT_OF_RANGE", () -> Negotiation.open(lkr("450"), terms(true, "600", DEPARTURE), NOW));
    }

    @Test
    void counterOffersAreLimited() {
        var last = Negotiation.open(lkr("3200"), TERMS, NOW)
                .counter(OWNER, lkr("4400"), TERMS, NOW)
                .counter(PASSENGER, lkr("3400"), TERMS, NOW)
                .counter(OWNER, lkr("4200"), TERMS, NOW);
        refused("NO_MORE_COUNTER_OFFERS", () -> last.counter(PASSENGER, lkr("3600"), TERMS, NOW));
        assertThat(last.accept(PASSENGER, TERMS, NOW).seatPrice()).isEqualByComparingTo("4200");
    }

    @Test
    void answersComeInTime() {
        var offer = Negotiation.open(lkr("3500"), TERMS, NOW);
        assertThat(offer.accept(OWNER, TERMS, offer.validUntil().minusSeconds(1)).status()).isEqualTo(Status.ACCEPTED);
        refused("OFFER_EXPIRED", () -> offer.accept(OWNER, TERMS, offer.validUntil()));
    }

    @Test
    void nothingIsValidAfterDeparture() {
        var soon = terms(true, "4500", NOW.plus(Duration.ofHours(2)));
        assertThat(Negotiation.open(lkr("4000"), soon, NOW).validUntil()).isEqualTo(soon.departure());
        refused("TRIP_NOT_ON_SALE", () -> Negotiation.open(lkr("4000"), terms(true, "4500", NOW), NOW));
    }

    @Test
    void negotiationCanBeSwitchedOff() {
        refused("NEGOTIATION_CLOSED", () -> Negotiation.open(lkr("4000"), terms(false, "4500", DEPARTURE), NOW));
    }

    @Test
    void passengerWithdraws() {
        assertThat(Negotiation.open(lkr("4000"), TERMS, NOW).withdraw().status()).isEqualTo(Status.WITHDRAWN);
    }
}
