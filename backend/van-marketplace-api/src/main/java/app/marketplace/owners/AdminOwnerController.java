package app.marketplace.owners;

import app.marketplace.owners.OwnerChecks.BankDecisionInput;
import app.marketplace.owners.OwnerChecks.BankDetail;
import app.marketplace.owners.OwnerChecks.BankSummary;
import app.marketplace.owners.OwnerChecks.DecisionInput;
import app.marketplace.owners.OwnerChecks.Detail;
import app.marketplace.owners.OwnerChecks.Summary;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin")
@Tag(name = "Companies, admin")
class AdminOwnerController {

    private final OwnerChecks checks;

    AdminOwnerController(OwnerChecks checks) {
        this.checks = checks;
    }

    @GetMapping("/owners")
    @Operation(operationId = "listCompanies", summary = "Companies, those that wait for a check first")
    List<Summary> list(@RequestParam(required = false) String status) {
        return checks.list(status);
    }

    @GetMapping("/owners/{id}")
    @Operation(operationId = "getCompanyCheck", summary = "All details of a company. Each look is recorded")
    Detail detail(@PathVariable UUID id) {
        return checks.detail(id);
    }

    @GetMapping("/owners/{id}/documents/{documentId}")
    @Operation(operationId = "openCheckedCompanyDocument", summary = "A paper of a company")
    ResponseEntity<byte[]> openDocument(@PathVariable UUID id, @PathVariable UUID documentId) {
        return checks.openDocument(id, documentId);
    }

    @PostMapping("/owners/{id}/decision")
    @Operation(operationId = "decideCompany", summary = "Approve, ask for more, reject, suspend or restore")
    Detail decide(@PathVariable UUID id, @Valid @RequestBody DecisionInput input) {
        return checks.decide(id, input);
    }

    @GetMapping("/bank-accounts")
    @Operation(operationId = "listBankAccounts", summary = "Bank accounts, those that wait for a check first")
    List<BankSummary> bankAccounts() {
        return checks.bankAccounts();
    }

    @GetMapping("/bank-accounts/{id}")
    @Operation(operationId = "getBankAccountCheck", summary = "A bank account with its full number. Each look is recorded")
    BankDetail bankAccount(@PathVariable UUID id) {
        return checks.bankAccount(id);
    }

    @GetMapping("/bank-accounts/{id}/proof")
    @Operation(operationId = "openBankProof", summary = "The photo of the bank book")
    ResponseEntity<byte[]> openBankProof(@PathVariable UUID id) {
        return checks.openBankProof(id);
    }

    @PostMapping("/bank-accounts/{id}/decision")
    @Operation(operationId = "decideBankAccount", summary = "Approve or refuse a bank account")
    BankDetail decide(@PathVariable UUID id, @Valid @RequestBody BankDecisionInput input) {
        return checks.decide(id, input);
    }
}
