package app.marketplace.admin;

import app.marketplace.carsharing.CarOwnerChecks;
import app.marketplace.common.Checks.Waiting;
import app.marketplace.drivers.DriverChecks;
import app.marketplace.owners.OwnerChecks;
import app.marketplace.payments.BookingPayments;
import app.marketplace.refunds.RefundsToApprove;
import app.marketplace.settlements.PayoutsStuck;
import app.marketplace.support.Help;
import app.marketplace.vehicles.VehicleReview;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.NotNull;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/dashboard")
@Tag(name = "Dashboard, admin")
class DashboardController {

    @Schema(name = "AdminDashboard", description = "What waits for an admin")
    record View(
            @NotNull Waiting companies, @NotNull Waiting bankAccounts, @NotNull Waiting drivers, @NotNull Waiting vehicles,
            @NotNull Waiting carOwners, @NotNull Waiting sharedCars, @NotNull Waiting emergencies, @NotNull Waiting help,
            @NotNull Waiting refunds, @Schema(description = "Payments that have not reached the bank in the usual time") @NotNull Waiting latePayments,
            @Schema(description = "Payouts that do not go on by themselves") @NotNull Waiting payouts) {}

    private final OwnerChecks owners;
    private final DriverChecks drivers;
    private final VehicleReview vehicles;
    private final CarOwnerChecks carSharing;
    private final Help help;
    private final RefundsToApprove refunds;
    private final BookingPayments payments;
    private final PayoutsStuck payouts;

    DashboardController(
            OwnerChecks owners, DriverChecks drivers, VehicleReview vehicles, CarOwnerChecks carSharing, Help help, RefundsToApprove refunds, BookingPayments payments,
            PayoutsStuck payouts) {
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.carSharing = carSharing;
        this.help = help;
        this.refunds = refunds;
        this.payments = payments;
        this.payouts = payouts;
    }

    @GetMapping
    @Operation(operationId = "getAdminDashboard", summary = "How many checks wait, and since when")
    View get() {
        return new View(owners.waitingCompanies(), owners.waitingBankAccounts(), drivers.waiting(), vehicles.waiting(),
                carSharing.waitingOwners(), carSharing.waitingCars(), help.emergencies(), help.unanswered(), refunds.waiting(), payments.late(), payouts.waiting());
    }
}
