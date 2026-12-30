package app.marketplace.carsharing.domain;

import static app.marketplace.carsharing.domain.CostSharing.Problem.DRIVER_CARRIES_NO_SHARE;
import static app.marketplace.carsharing.domain.CostSharing.Problem.FUEL_COST_TOO_HIGH;
import static app.marketplace.carsharing.domain.CostSharing.Problem.SEAT_PRICE_ABOVE_COST;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatIllegalArgumentException;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class CostSharingTest {

    private static final BigDecimal MAX_FUEL_PER_KM = new BigDecimal("40");

    private static CostSharing trip(String fuel, String toll, int seats, String share) {
        return new CostSharing(new BigDecimal(fuel), new BigDecimal(toll), 400_000, seats, new BigDecimal(share));
    }

    @ParameterizedTest
    @CsvSource({"10000,1000,3,75,2750.00", "10000,0,3,100,3333.33", "0,0,2,50,0.00", "10001,0,4,80,2000.20"})
    void seatPriceNeverAddsUpToMoreThanTheSharedCost(String fuel, String toll, int seats, String share, BigDecimal expected) {
        var costs = trip(fuel, toll, seats, share);
        assertThat(costs.highestSeatPrice()).isEqualTo(expected);
        var shared = costs.fuelCost().add(costs.tollCost()).multiply(costs.sharePercent()).movePointLeft(2);
        assertThat(costs.highestSeatPrice().multiply(BigDecimal.valueOf(seats))).isLessThanOrEqualTo(shared);
    }

    @ParameterizedTest
    @CsvSource({"1,50.00", "2,66.66", "3,75.00", "4,80.00"})
    void theDriverCountsAsOneTraveller(int seats, BigDecimal expected) {
        assertThat(CostSharing.largestShareWithDriver(seats)).isEqualTo(expected);
    }

    @Test
    void namesTheReasonForARefusal() {
        var price = new BigDecimal("2750");
        assertThat(trip("10000", "1000", 3, "75").check(price, MAX_FUEL_PER_KM, true)).isNull();
        assertThat(trip("10000", "1000", 3, "75").check(new BigDecimal("2750.01"), MAX_FUEL_PER_KM, true)).isEqualTo(SEAT_PRICE_ABOVE_COST);
        assertThat(trip("10000", "1000", 3, "76").check(price, MAX_FUEL_PER_KM, true)).isEqualTo(DRIVER_CARRIES_NO_SHARE);
        assertThat(trip("10000", "1000", 3, "76").check(price, MAX_FUEL_PER_KM, false)).isNull();
        assertThat(trip("16000", "0", 3, "75").check(price, MAX_FUEL_PER_KM, true)).isNull();
        assertThat(trip("16000.01", "0", 3, "75").check(price, MAX_FUEL_PER_KM, true)).isEqualTo(FUEL_COST_TOO_HIGH);
    }

    @Test
    void refusesImpossibleInput() {
        assertThatIllegalArgumentException().isThrownBy(() -> trip("-1", "0", 3, "75"));
        assertThatIllegalArgumentException().isThrownBy(() -> trip("1", "0", 0, "75"));
        assertThatIllegalArgumentException().isThrownBy(() -> trip("1", "0", 3, "100.01"));
    }
}
