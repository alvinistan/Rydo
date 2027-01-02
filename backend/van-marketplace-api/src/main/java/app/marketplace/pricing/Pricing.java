package app.marketplace.pricing;

import app.marketplace.businessrules.BusinessRules;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.IntStream;
import org.springframework.stereotype.Service;

/** The money terms of a sale. */
@Service
public class Pricing {

    public record Commission(UUID ruleId, BigDecimal percent) {}

    @Schema(name = "RefundStep", description = "The part of the price that comes back when at least this many hours are left")
    public record Step(@NotNull Integer hoursBefore, @NotNull BigDecimal percent) {}

    /**
     * What comes back after cancelling, for vans and for shared cars.
     *
     * @param steps from early to late. The last one counts until the departure
     */
    public record Cancellation(UUID ruleId, List<Step> steps) {

        /** The same terms, but never more than this part. Null changes nothing. */
        public Cancellation atMost(BigDecimal percent) {
            if (percent == null) {
                return this;
            }
            var lower = steps.stream().map(step -> new Step(step.hoursBefore(), step.percent().min(percent))).toList();
            // Of steps that are the same now, only the last one counts.
            return new Cancellation(ruleId, IntStream.range(0, lower.size())
                    .filter(i -> i == lower.size() - 1 || lower.get(i).percent().compareTo(lower.get(i + 1).percent()) != 0).mapToObj(lower::get).toList());
        }

        /** The part that comes back at this moment. */
        public BigDecimal percentAt(Instant departsAt, Instant moment) {
            return step(departsAt, moment).percent();
        }

        public BigDecimal refund(BigDecimal amount, Instant departsAt, Instant moment) {
            return amount.multiply(percentAt(departsAt, moment)).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
        }

        /** Until when the part of this moment comes back. Afterwards it is less, or the trip has left. */
        public Instant until(Instant departsAt, Instant moment) {
            return start(step(departsAt, moment), departsAt);
        }

        private Step step(Instant departsAt, Instant moment) {
            return steps.stream().filter(step -> !moment.isAfter(start(step, departsAt))).findFirst().orElse(steps.getLast());
        }

        private static Instant start(Step step, Instant departsAt) {
            return departsAt.minus(Duration.ofHours(step.hoursBefore()));
        }
    }

    private final BusinessRules rules;

    Pricing(BusinessRules rules) {
        this.rules = rules;
    }

    public Commission commission(UUID ownerId, String productType) {
        var rule = rules.current("COMMISSION", ownerId, productType);
        return new Commission(rule.id(), number(rule, "percent"));
    }

    public Cancellation cancellation(UUID ownerId, String productType) {
        return cancellation(rules.current("CANCELLATION", ownerId, productType));
    }

    /** The terms that were in force when a booking was made. */
    public Cancellation cancellation(UUID ruleId) {
        return cancellation(rules.byId(ruleId));
    }

    /** The commission of the rule that a booking was made under. */
    public Commission commission(UUID ruleId) {
        return new Commission(ruleId, number(rules.byId(ruleId), "percent"));
    }

    /** The commission on this amount, under the rule that a booking was made under. */
    public BigDecimal share(BigDecimal amount, UUID commissionRuleId) {
        return amount.multiply(commission(commissionRuleId).percent()).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    /** Whether passengers of this company may pay the driver. Only an admin can allow it. */
    public boolean cashAllowed(UUID ownerId, String productType) {
        return Boolean.TRUE.equals(rules.current("CASH_PAYMENT", ownerId, productType).value().get("enabled"));
    }

    private static Cancellation cancellation(BusinessRules.Rule rule) {
        if (rule.value().get("steps") instanceof List<?> steps) {
            return new Cancellation(rule.id(), steps.stream().map(step -> {
                var fields = (Map<?, ?>) step;
                return new Step(new BigDecimal(fields.get("hoursBefore").toString()).intValueExact(), new BigDecimal(fields.get("percent").toString()));
            }).toList());
        }
        // Older bookings have one free time and one part after it.
        var free = number(rule, "freeUntilHours").intValue();
        var late = new Step(0, number(rule, "lateRefundPercent"));
        var all = new Step(free, BigDecimal.valueOf(100));
        return new Cancellation(rule.id(), free == 0 ? List.of(all) : List.of(all, late));
    }

    private static BigDecimal number(BusinessRules.Rule rule, String field) {
        return new BigDecimal(String.valueOf(rule.value().get(field)));
    }
}
