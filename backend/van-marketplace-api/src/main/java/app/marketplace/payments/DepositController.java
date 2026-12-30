package app.marketplace.payments;

import app.marketplace.payments.DepositDto.Input;
import app.marketplace.payments.DepositDto.Reconciliation;
import app.marketplace.payments.DepositDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/deposits")
@Tag(name = "Money, admin")
class DepositController {

    private final Deposits deposits;

    DepositController(Deposits deposits) {
        this.deposits = deposits;
    }

    @GetMapping
    @Operation(operationId = "getReconciliation", summary = "Payments that have not reached the bank, and the deposits of the payment company")
    Reconciliation list() {
        return deposits.list();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "recordDeposit", summary = "Record a deposit of the payment company with its payments")
    View add(@Valid @RequestBody Input input) {
        return deposits.add(input);
    }
}
