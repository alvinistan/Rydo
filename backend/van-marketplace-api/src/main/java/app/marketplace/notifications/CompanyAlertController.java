package app.marketplace.notifications;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/owner/alerts")
@Tag(name = "Notifications")
class CompanyAlertController {

    private final CompanyAlerts alerts;

    CompanyAlertController(CompanyAlerts alerts) {
        this.alerts = alerts;
    }

    @GetMapping
    @Operation(operationId = "getCompanyAlerts", summary = "What my company wants to be told about")
    CompanyAlerts.Choice get() {
        return alerts.mine();
    }

    @PutMapping
    @Operation(operationId = "chooseCompanyAlerts", summary = "Choose it. Messages about money, emergencies, moves and checks are always sent")
    CompanyAlerts.Choice choose(@Valid @RequestBody CompanyAlerts.Choice input) {
        return alerts.choose(input);
    }
}
