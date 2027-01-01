package app.marketplace.support;

import app.marketplace.support.HelpDto.ReasonInput;
import app.marketplace.support.HelpDto.ReportedPerson;
import app.marketplace.support.HelpDto.WarningInput;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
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
@RequestMapping("/api/v1/admin/car-sharing/reported-people")
@Tag(name = "Car Sharing, admin")
class ReportedPeopleController {

    private final ReportedPeople people;

    ReportedPeopleController(ReportedPeople people) {
        this.people = people;
    }

    @GetMapping
    @Operation(operationId = "listReportedPeople", summary = "People of shared cars with reports about them, those with open reports first")
    List<ReportedPerson> list() {
        return people.list();
    }

    @PostMapping("/{userId}/warning")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "warnReportedPerson", summary = "Write a warning to a car owner or a passenger. It does not say who wrote a report")
    void warn(@PathVariable UUID userId, @Valid @RequestBody WarningInput input) {
        people.warn(userId, input.role(), input.text());
    }

    @PostMapping("/{userId}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "blockReportedPassenger", summary = "Stop a passenger from booking shared cars. Paid seats stay")
    void block(@PathVariable UUID userId, @Valid @RequestBody ReasonInput input) {
        people.block(userId, input.reason());
    }

    @PostMapping("/{userId}/unblock")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "unblockReportedPassenger", summary = "Let a passenger book shared cars again")
    void unblock(@PathVariable UUID userId) {
        people.unblock(userId);
    }
}
