package app.marketplace.privatehire;

import app.marketplace.privatehire.HireDto.AcceptInput;
import app.marketplace.privatehire.HireDto.Accepted;
import app.marketplace.privatehire.HireDto.QuoteInput;
import app.marketplace.privatehire.HireDto.RequestInput;
import app.marketplace.privatehire.HireDto.RequestView;
import app.marketplace.privatehire.HireDto.VanChoice;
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

/** Passengers ask for a van and choose a price. Companies see what they could drive, without knowing who asks. */
@RestController
@RequestMapping("/api/v1/private-hires")
@Tag(name = "Full van hire")
class HireController {

    private final Hires hires;

    HireController(Hires hires) {
        this.hires = hires;
    }

    @PostMapping("/requests")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "askForVan", summary = "Ask companies for a price")
    RequestView ask(@Valid @RequestBody RequestInput input) {
        return hires.ask(input);
    }

    @GetMapping("/requests")
    @Operation(operationId = "listHireRequests", summary = "Own requests with the prices, the newest first")
    List<RequestView> list() {
        return hires.list();
    }

    @GetMapping("/requests/{id}")
    @Operation(operationId = "getHireRequest", summary = "One own request with its prices")
    RequestView get(@PathVariable UUID id) {
        return hires.get(id);
    }

    @PostMapping("/requests/{id}/cancel")
    @Operation(operationId = "cancelHireRequest", summary = "Stop asking")
    RequestView cancel(@PathVariable UUID id) {
        return hires.cancel(id);
    }

    @PostMapping("/quotes/{id}/accept")
    @Operation(operationId = "acceptHireQuote", summary = "Reserve the van at this price while the passenger pays. Asking twice gives the same booking")
    Accepted accept(@PathVariable UUID id, @Valid @RequestBody AcceptInput input) {
        return new Accepted(hires.accept(id, input));
    }

    @GetMapping("/leads")
    @Operation(operationId = "listHireLeads", summary = "Requests that a van of the own company could drive, and those it has answered")
    List<RequestView> leads() {
        return hires.leads();
    }

    @GetMapping("/leads/{id}/vans")
    @Operation(operationId = "listHireVans", summary = "Own vans and drivers that are free for this request")
    List<VanChoice> vans(@PathVariable UUID id) {
        return hires.vans(id);
    }

    @PostMapping("/leads/{id}/dismiss")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "dismissHireLead", summary = "Not interested in this request")
    void dismiss(@PathVariable UUID id) {
        hires.dismiss(id);
    }

    @PostMapping("/quotes")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "sendHireQuote", summary = "Send a price. It cannot be changed, only withdrawn")
    RequestView quote(@Valid @RequestBody QuoteInput input) {
        return hires.quote(input);
    }

    @PostMapping("/quotes/{id}/withdraw")
    @Operation(operationId = "withdrawHireQuote", summary = "Take back a price that nobody has accepted")
    RequestView withdraw(@PathVariable UUID id) {
        return hires.withdraw(id);
    }
}
