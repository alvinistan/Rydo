package app.marketplace.support;

import app.marketplace.support.HelpDto.AnswerInput;
import app.marketplace.support.HelpDto.Case;
import app.marketplace.support.HelpDto.CaseRow;
import app.marketplace.support.HelpDto.CompanyCase;
import app.marketplace.support.HelpDto.ComplaintInput;
import app.marketplace.support.HelpDto.EmergencyInput;
import app.marketplace.support.HelpDto.Input;
import app.marketplace.support.HelpDto.MessageInput;
import app.marketplace.support.HelpDto.Side;
import app.marketplace.support.HelpDto.Status;
import app.marketplace.support.HelpDto.Ticket;
import app.marketplace.support.HelpDto.VanPlace;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Everybody sees only the own messages. The paths below /admin are only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Help")
class HelpController {

    private final Help help;

    HelpController(Help help) {
        this.help = help;
    }

    @GetMapping("/help")
    @Operation(operationId = "listHelp", summary = "What the person asked, the newest first. The passenger app also shows what a car owner wrote")
    List<Ticket> mine(@RequestParam Side side) {
        return help.mine(side);
    }

    @PostMapping("/help")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "askForHelp", summary = "Ask the team, or report a problem on a trip")
    Ticket ask(@Valid @RequestBody Input input) {
        return help.ask(input);
    }

    @PostMapping("/help/emergency")
    @Operation(operationId = "reportEmergency", summary = "Alert the team. Pressed again, it is the same emergency")
    Ticket emergency(@Valid @RequestBody EmergencyInput input) {
        return help.emergency(input);
    }

    @GetMapping("/help/{id}")
    @Operation(operationId = "getHelp", summary = "One own conversation")
    Ticket one(@PathVariable UUID id) {
        return help.own(id);
    }

    @PostMapping("/help/{id}/messages")
    @Operation(operationId = "writeHelpMessage", summary = "Write again in an own conversation")
    Ticket write(@PathVariable UUID id, @Valid @RequestBody MessageInput input) {
        return help.write(id, input.text());
    }

    @GetMapping("/owner/help/{id}")
    @Operation(operationId = "getCompanyCase", summary = "A complaint that the team asked the company about")
    CompanyCase companyCase(@PathVariable UUID id) {
        return help.companyCase(id);
    }

    @PostMapping("/owner/help/{id}/messages")
    @Operation(operationId = "answerAsCompany", summary = "What the company says about a complaint. Only the team reads it")
    CompanyCase companyAnswers(@PathVariable UUID id, @Valid @RequestBody MessageInput input) {
        return help.companyAnswers(id, input.text());
    }

    @GetMapping("/admin/help")
    @Operation(operationId = "listHelpCases", summary = "Emergencies first, then who has waited longest")
    List<CaseRow> list(@RequestParam @NotEmpty List<Status> status) {
        return help.list(status);
    }

    @GetMapping("/admin/help/{id}")
    @Operation(operationId = "getHelpCase", summary = "One conversation with the trip and the notes of the team")
    Case of(@PathVariable UUID id) {
        return help.one(id);
    }

    @PostMapping("/admin/help/{id}/messages")
    @Operation(operationId = "answerHelp", summary = "Answer the person, write to the person and the company, or write a note for the team")
    Case answer(@PathVariable UUID id, @Valid @RequestBody AnswerInput input) {
        return help.answer(id, input.text(), input.to());
    }

    @PostMapping("/admin/help/{id}/close")
    @Operation(operationId = "closeHelp", summary = "Close it with a note of what was done")
    Case close(@PathVariable UUID id, @Valid @RequestBody MessageInput input) {
        return help.close(id, input.text());
    }

    @PostMapping("/admin/help/{id}/refund")
    @Operation(operationId = "decideComplaint", summary = "Send money back after a complaint and close it. Both sides are told")
    Case refund(@PathVariable UUID id, @Valid @RequestBody ComplaintInput input) {
        return help.refund(id, input.amount(), input.payer());
    }

    @PostMapping("/admin/help/{id}/take")
    @Operation(operationId = "takeEmergency", summary = "Take care of an emergency. The alarm stops for the whole team")
    Case take(@PathVariable UUID id) {
        return help.take(id);
    }

    @PostMapping("/admin/help/{id}/van-place")
    @Operation(operationId = "seeVanPlace", summary = "Where the van or shared car was last, only in an open emergency. Each look is written to the audit log")
    VanPlace place(@PathVariable UUID id) {
        return help.vanPlace(id);
    }
}
