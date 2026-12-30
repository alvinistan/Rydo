package app.marketplace.drivers;

import app.marketplace.common.files.DocumentView;
import app.marketplace.drivers.DriverDto.DecisionInput;
import app.marketplace.drivers.DriverDto.Detail;
import app.marketplace.drivers.DriverDto.DocumentType;
import app.marketplace.drivers.DriverDto.Invitation;
import app.marketplace.drivers.DriverDto.LeaveInput;
import app.marketplace.drivers.DriverDto.OwnerView;
import app.marketplace.drivers.DriverDto.Profile;
import app.marketplace.drivers.DriverDto.ProfileInput;
import app.marketplace.drivers.DriverDto.Summary;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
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

@RestController
@RequestMapping("/api/v1")
@Tag(name = "Drivers")
class DriverController {

    private final CompanyDrivers company;
    private final DriverProfiles profiles;
    private final DriverChecks checks;

    DriverController(CompanyDrivers company, DriverProfiles profiles, DriverChecks checks) {
        this.company = company;
        this.profiles = profiles;
        this.checks = checks;
    }

    @GetMapping("/drivers")
    @Operation(operationId = "listDrivers", summary = "The drivers of my company")
    List<OwnerView> list() {
        return company.list();
    }

    @PostMapping("/drivers")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "inviteDriver", summary = "Add a driver by mobile number. The owner may add their own number")
    OwnerView invite(@Valid @RequestBody Invitation input) {
        return company.invite(input);
    }

    @GetMapping("/drivers/{id}")
    @Operation(operationId = "getDriver", summary = "One driver of my company")
    OwnerView get(@PathVariable UUID id) {
        return company.get(id);
    }

    @DeleteMapping("/drivers/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "removeDriver", summary = "The driver no longer works for my company")
    void remove(@PathVariable UUID id) {
        company.remove(id);
    }

    @PostMapping("/drivers/{id}/availability")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addDriverLeave", summary = "Days on which the driver is away")
    OwnerView addLeave(@PathVariable UUID id, @Valid @RequestBody LeaveInput input) {
        return company.addLeave(id, input);
    }

    @DeleteMapping("/drivers/{id}/availability/{leaveId}")
    @Operation(operationId = "removeDriverLeave", summary = "The driver is there on these days after all")
    OwnerView removeLeave(@PathVariable UUID id, @PathVariable UUID leaveId) {
        return company.removeLeave(id, leaveId);
    }

    @GetMapping("/driver/profile")
    @Operation(operationId = "getDriverProfile", summary = "Me as a driver, or the invitation to my number. 404 NOT_A_DRIVER without one")
    Profile profile() {
        return profiles.get();
    }

    @PutMapping("/driver/profile")
    @Operation(operationId = "saveDriverProfile", summary = "Join the company, or change my details before they are checked")
    Profile saveProfile(@Valid @RequestBody ProfileInput input) {
        return profiles.save(input);
    }

    @PostMapping(path = "/driver/documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addDriverDocument", summary = "Send a paper: JPEG, PNG or PDF, up to 10 MB. LICENCE_FRONT needs its end date")
    DocumentView addDocument(@RequestParam DocumentType type, @RequestParam(required = false) LocalDate expiresOn, @RequestPart MultipartFile file) {
        return profiles.addDocument(type, file, expiresOn);
    }

    @GetMapping("/driver/documents/{id}")
    @Operation(operationId = "openDriverDocument", summary = "One of my own papers")
    ResponseEntity<byte[]> openDocument(@PathVariable UUID id) {
        return profiles.openDocument(id);
    }

    @PostMapping("/driver/submit")
    @Operation(operationId = "submitDriver", summary = "Send my papers for checking")
    Profile submit() {
        return profiles.submit();
    }

    @GetMapping("/admin/drivers")
    @Operation(operationId = "listDriverChecks", summary = "Drivers of all companies, those that wait for a check first")
    List<Summary> checks() {
        return checks.list();
    }

    @GetMapping("/admin/drivers/{id}")
    @Operation(operationId = "getDriverCheck", summary = "All details of a driver. Each look is recorded")
    Detail check(@PathVariable UUID id) {
        return checks.detail(id);
    }

    @GetMapping("/admin/drivers/{id}/documents/{documentId}")
    @Operation(operationId = "openCheckedDriverDocument", summary = "A paper of a driver")
    ResponseEntity<byte[]> openCheckedDocument(@PathVariable UUID id, @PathVariable UUID documentId) {
        return checks.openDocument(id, documentId);
    }

    @PostMapping("/admin/drivers/{id}/decision")
    @Operation(operationId = "decideDriver", summary = "Approve, ask for more, reject, suspend or restore")
    Detail decide(@PathVariable UUID id, @Valid @RequestBody DecisionInput input) {
        return checks.decide(id, input);
    }
}
