package app.marketplace.businessrules;

import app.marketplace.businessrules.BusinessRuleAdmin.Changes;
import app.marketplace.businessrules.BusinessRuleAdmin.RuleView;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/business-rules")
@Tag(name = "Business rules, admin")
class BusinessRuleController {

    private final BusinessRuleAdmin rules;

    BusinessRuleController(BusinessRuleAdmin rules) {
        this.rules = rules;
    }

    @GetMapping
    @Operation(operationId = "listBusinessRules", summary = "All rules: running, planned and ended")
    List<RuleView> all() {
        return rules.all();
    }

    @PostMapping
    @Operation(operationId = "changeBusinessRules", summary = "Change rules from a day on. Either all changes are saved or none")
    List<RuleView> change(@Valid @RequestBody Changes changes) {
        rules.change(changes);
        return rules.all();
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "removeBusinessRule", summary = "Cancel a planned rule, or end a running rule for one service")
    void remove(@PathVariable UUID id) {
        rules.remove(id);
    }
}
