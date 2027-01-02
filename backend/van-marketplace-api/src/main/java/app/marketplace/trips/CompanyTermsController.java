package app.marketplace.trips;

import app.marketplace.owners.Owners;
import app.marketplace.pricing.Pricing;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.Arrays;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/owner/terms")
@Tag(name = "My company")
class CompanyTermsController {

    @Schema(name = "CompanyTerms", description = "What the platform has set for new bookings of one service")
    record Terms(@NotNull TripDto.Product product, @NotNull BigDecimal commissionPercent, @NotNull List<RefundStep> refunds) {}

    @Schema(name = "CompanyRefundStep", description = "From this many hours before departure")
    record RefundStep(@NotNull Integer hoursBefore, @NotNull BigDecimal percent) {}

    private final Owners owners;
    private final Pricing pricing;

    CompanyTermsController(Owners owners, Pricing pricing) {
        this.owners = owners;
        this.pricing = pricing;
    }

    @GetMapping
    @Operation(operationId = "getCompanyTerms", summary = "Commission and refunds for new bookings of my company")
    List<Terms> get() {
        var owner = owners.current().id();
        return Arrays.stream(TripDto.Product.values()).map(product -> new Terms(
                product, pricing.commission(owner, product.name()).percent(),
                pricing.cancellation(owner, product.name()).steps().stream().map(step -> new RefundStep(step.hoursBefore(), step.percent())).toList())).toList();
    }
}
