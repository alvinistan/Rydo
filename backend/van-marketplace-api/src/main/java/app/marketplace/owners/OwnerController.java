package app.marketplace.owners;

import app.marketplace.common.files.DocumentView;
import app.marketplace.owners.OwnerRegistration.BankInput;
import app.marketplace.owners.OwnerRegistration.ContactInput;
import app.marketplace.owners.OwnerRegistration.DocumentType;
import app.marketplace.owners.OwnerRegistration.Input;
import app.marketplace.owners.OwnerRegistration.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/** The company of the person who is logged in. No address holds an id of a company, so nobody can ask for another one. */
@RestController
@RequestMapping("/api/v1/owner")
@Tag(name = "My company")
class OwnerController {

    private final OwnerRegistration registration;

    OwnerController(OwnerRegistration registration) {
        this.registration = registration;
    }

    @GetMapping
    @Operation(operationId = "getCompany", summary = "My company, its papers and bank accounts. 404 NO_COMPANY before registration")
    View get() {
        return registration.mine();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "registerCompany", summary = "Register a company, or yourself with a van")
    View register(@Valid @RequestBody Input input) {
        return registration.register(input);
    }

    @PutMapping
    @Operation(operationId = "updateCompany", summary = "Change the details before they are checked")
    View update(@Valid @RequestBody Input input) {
        return registration.update(input);
    }

    @PutMapping("/contact")
    @Operation(operationId = "updateCompanyContact", summary = "The phone number and the town, also after the check. The name and the papers stay as they were checked")
    View contact(@Valid @RequestBody ContactInput input) {
        return registration.contact(input);
    }

    @PostMapping(path = "/documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addCompanyDocument", summary = "Send a paper: JPEG, PNG or PDF, up to 10 MB")
    DocumentView addDocument(@RequestParam DocumentType type, @RequestPart MultipartFile file) {
        return registration.addDocument(type, file);
    }

    @GetMapping("/documents/{id}")
    @Operation(operationId = "openCompanyDocument", summary = "One of my own papers")
    ResponseEntity<byte[]> openDocument(@PathVariable UUID id) {
        return registration.openDocument(id);
    }

    @PostMapping("/submit")
    @Operation(operationId = "submitCompany", summary = "Send the company for checking")
    View submit() {
        return registration.submit();
    }

    @GetMapping("/banks")
    @Operation(operationId = "listBanks", summary = "Banks that payouts can go to")
    List<Banks.Bank> banks() {
        return Banks.all();
    }

    @PostMapping("/bank-accounts")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addBankAccount", summary = "Send a bank account for checking. Send a BANK_PROOF paper first")
    View addBankAccount(@Valid @RequestBody BankInput input) {
        return registration.addBankAccount(input);
    }
}
