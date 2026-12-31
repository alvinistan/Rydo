package app.marketplace.payments;

import app.marketplace.payments.DepositDto.Input;
import app.marketplace.payments.DepositDto.Reconciliation;
import app.marketplace.payments.DepositDto.View;
import app.marketplace.payments.PaymentDto.OfBooking;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin")
@Tag(name = "Money, admin")
class DepositController {

    private final Deposits deposits;
    private final BookingPayments payments;

    DepositController(Deposits deposits, BookingPayments payments) {
        this.deposits = deposits;
        this.payments = payments;
    }

    @GetMapping("/bookings/{reference}/payments")
    @Operation(operationId = "listBookingPayments", summary = "Every online payment of one booking, the oldest first")
    List<OfBooking> ofBooking(@PathVariable String reference) {
        return payments.of(reference);
    }

    @GetMapping("/deposits")
    @Operation(operationId = "getReconciliation", summary = "Payments that have not reached the bank, and the deposits of the payment company")
    Reconciliation list() {
        return deposits.list();
    }

    @PostMapping("/deposits")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "recordDeposit", summary = "Record a deposit of the payment company with its payments")
    View add(@Valid @RequestBody Input input) {
        return deposits.add(input);
    }
}
