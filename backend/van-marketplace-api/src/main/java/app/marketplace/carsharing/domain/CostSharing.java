package app.marketplace.carsharing.domain;

import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * The costs of one journey and the part that the passengers carry together when every offered seat is taken.
 * The limits come from the rule CS_COST_SHARING. cs_check_trip() in the database repeats these checks.
 */
public record CostSharing(BigDecimal fuelCost, BigDecimal tollCost, int distanceMetres, int seats, BigDecimal sharePercent) {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);

    public enum Problem { FUEL_COST_TOO_HIGH, DRIVER_CARRIES_NO_SHARE, SEAT_PRICE_ABOVE_COST }

    public CostSharing {
        if (fuelCost.signum() < 0 || tollCost.signum() < 0 || distanceMetres <= 0 || seats <= 0
                || sharePercent.signum() <= 0 || sharePercent.compareTo(HUNDRED) > 0) {
            throw new IllegalArgumentException("costs, distance, seats and share must be in range");
        }
    }

    /** The largest share when the driver counts as one traveller: 75% with 3 passenger seats. */
    public static BigDecimal largestShareWithDriver(int seats) {
        return BigDecimal.valueOf(100L * seats).divide(BigDecimal.valueOf(seats + 1L), 2, RoundingMode.DOWN);
    }

    /** The highest price of a seat. Rounded down, so that a full car never pays more than the shared cost. */
    public BigDecimal highestSeatPrice() {
        return fuelCost.add(tollCost).multiply(sharePercent)
                .divide(HUNDRED.multiply(BigDecimal.valueOf(seats)), 2, RoundingMode.DOWN);
    }

    /** The first reason why this price cannot be published, or null. */
    public Problem check(BigDecimal seatPrice, BigDecimal maxFuelCostPerKm, boolean driverPaysShare) {
        if (fuelCost.multiply(BigDecimal.valueOf(1000)).compareTo(maxFuelCostPerKm.multiply(BigDecimal.valueOf(distanceMetres))) > 0) {
            return Problem.FUEL_COST_TOO_HIGH;
        }
        if (driverPaysShare && sharePercent.compareTo(largestShareWithDriver(seats)) > 0) {
            return Problem.DRIVER_CARRIES_NO_SHARE;
        }
        return seatPrice.compareTo(highestSeatPrice()) > 0 ? Problem.SEAT_PRICE_ABOVE_COST : null;
    }
}
