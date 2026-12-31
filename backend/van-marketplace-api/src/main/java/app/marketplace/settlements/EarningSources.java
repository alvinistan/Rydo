package app.marketplace.settlements;

import app.marketplace.carsharing.CarEarnings;
import app.marketplace.commissions.Earnings;
import app.marketplace.settlements.PayoutDto.PayoutService;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Where the amounts of a statement come from. Each service keeps its own money lines, and the statements look the same. */
@Component
class EarningSources {

    interface Source {

        /** Whose rule about payout days counts. Null is the rule for everybody. */
        String productType();

        List<UUID> waitingOwners();

        Optional<Instant> readySince(UUID ownerId, BigDecimal hoursAfterTrip);

        Earnings.Totals join(UUID settlementId, UUID ownerId, BigDecimal hoursAfterTrip);

        List<Earnings.OfTrip> ofStatement(UUID settlementId);

        List<Earnings.OfTrip> waiting(UUID ownerId, BigDecimal hoursAfterTrip);
    }

    private final Source vans;
    private final Source cars;

    EarningSources(Earnings vans, CarEarnings cars) {
        this.vans = new Vans(vans);
        this.cars = new Cars(cars);
    }

    Source of(PayoutService service) {
        return switch (service) {
            case VAN -> vans;
            case CAR_SHARING -> cars;
        };
    }

    private record Vans(Earnings earnings) implements Source {

        @Override
        public String productType() {
            return null;
        }

        @Override
        public List<UUID> waitingOwners() {
            return earnings.waitingCompanies();
        }

        @Override
        public Optional<Instant> readySince(UUID ownerId, BigDecimal hoursAfterTrip) {
            return earnings.readySince(ownerId, hoursAfterTrip);
        }

        @Override
        public Earnings.Totals join(UUID settlementId, UUID ownerId, BigDecimal hoursAfterTrip) {
            return earnings.join(settlementId, ownerId, hoursAfterTrip);
        }

        @Override
        public List<Earnings.OfTrip> ofStatement(UUID settlementId) {
            return earnings.ofStatement(settlementId);
        }

        @Override
        public List<Earnings.OfTrip> waiting(UUID ownerId, BigDecimal hoursAfterTrip) {
            return earnings.waiting(ownerId, hoursAfterTrip);
        }
    }

    /** Nobody is moved to another car, and there is no cash. */
    private record Cars(CarEarnings earnings) implements Source {

        @Override
        public String productType() {
            return "CAR_SHARING";
        }

        @Override
        public List<UUID> waitingOwners() {
            return earnings.waitingOwners();
        }

        @Override
        public Optional<Instant> readySince(UUID ownerId, BigDecimal hoursAfterTrip) {
            return earnings.readySince(ownerId, hoursAfterTrip);
        }

        @Override
        public Earnings.Totals join(UUID settlementId, UUID ownerId, BigDecimal hoursAfterTrip) {
            var sums = earnings.join(settlementId, ownerId, hoursAfterTrip);
            return new Earnings.Totals(sums.fares(), sums.commission(), BigDecimal.ZERO, BigDecimal.ZERO);
        }

        @Override
        public List<Earnings.OfTrip> ofStatement(UUID settlementId) {
            return earnings.ofStatement(settlementId).stream().map(Cars::view).toList();
        }

        @Override
        public List<Earnings.OfTrip> waiting(UUID ownerId, BigDecimal hoursAfterTrip) {
            return earnings.waiting(ownerId, hoursAfterTrip).stream().map(Cars::view).toList();
        }

        private static Earnings.OfTrip view(CarEarnings.OfTrip trip) {
            return new Earnings.OfTrip(
                    trip.tripId(), trip.departsAt(), trip.arrivesAt(), trip.from(), trip.to(), trip.registrationNumber(), trip.bookings(), 0, trip.fares(), BigDecimal.ZERO,
                    trip.commission(), BigDecimal.ZERO, BigDecimal.ZERO, trip.earns(), Earnings.State.valueOf(trip.state().name()));
        }
    }
}
