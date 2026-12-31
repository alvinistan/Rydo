package app.marketplace.pricing;

import app.marketplace.businessrules.BusinessRules;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** The money terms of a sale. */
@Service
public class Pricing {

    public record Commission(UUID ruleId, BigDecimal percent) {}

    public record Cancellation(UUID ruleId, int freeUntilHours, BigDecimal lateRefundPercent) {}

    private final BusinessRules rules;

    Pricing(BusinessRules rules) {
        this.rules = rules;
    }

    public Commission commission(UUID ownerId, String productType) {
        var rule = rules.current("COMMISSION", ownerId, productType);
        return new Commission(rule.id(), number(rule, "percent"));
    }

    public Cancellation cancellation(UUID ownerId, String productType) {
        var rule = rules.current("CANCELLATION", ownerId, productType);
        return new Cancellation(rule.id(), number(rule, "freeUntilHours").intValue(), number(rule, "lateRefundPercent"));
    }

    /** The terms that were in force when a booking was made. */
    public Cancellation cancellation(UUID ruleId) {
        var rule = rules.byId(ruleId);
        return new Cancellation(rule.id(), number(rule, "freeUntilHours").intValue(), number(rule, "lateRefundPercent"));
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

    private static BigDecimal number(BusinessRules.Rule rule, String field) {
        return new BigDecimal(String.valueOf(rule.value().get(field)));
    }
}
