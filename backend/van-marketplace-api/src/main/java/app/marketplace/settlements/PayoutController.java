package app.marketplace.settlements;

import app.marketplace.settlements.PayoutDto.AdminView;
import app.marketplace.settlements.PayoutDto.Board;
import app.marketplace.settlements.PayoutDto.Confirmation;
import app.marketplace.settlements.PayoutDto.Detail;
import app.marketplace.settlements.PayoutDto.FileView;
import app.marketplace.settlements.PayoutDto.Overview;
import app.marketplace.settlements.PayoutDto.Return;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** A company sees its own payouts. The paths below /admin are only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Payouts")
class PayoutController {

    private final Payouts payouts;
    private final BankTransfers transfers;

    PayoutController(Payouts payouts, BankTransfers transfers) {
        this.payouts = payouts;
        this.transfers = transfers;
    }

    @GetMapping("/owner/earnings")
    @Operation(operationId = "getEarnings", summary = "The next payout of my company, what waits for a later one, and earlier payouts")
    Overview mine() {
        return payouts.mine();
    }

    @GetMapping("/owner/earnings/{id}")
    @Operation(operationId = "getMyPayout", summary = "One statement of my company with its trips")
    Detail mine(@PathVariable UUID id) {
        return payouts.mine(id);
    }

    @GetMapping("/admin/payouts")
    @Operation(operationId = "listPayouts", summary = "Payout statements, the open ones first, and the lists for the bank")
    Board list() {
        return new Board(payouts.list(), transfers.files());
    }

    @GetMapping("/admin/payouts/{id}")
    @Operation(operationId = "getPayout", summary = "One statement with its trips")
    Detail detail(@PathVariable UUID id) {
        return payouts.detail(id);
    }

    @PostMapping("/admin/payouts/{id}/approve")
    @Operation(operationId = "approvePayout", summary = "Approve a statement, when the rules say that an admin must")
    AdminView approve(@PathVariable UUID id) {
        return payouts.approve(id);
    }

    @PostMapping("/admin/payouts/{id}/send-again")
    @Operation(operationId = "sendPayoutAgain", summary = "Prepare a new transfer after the bank sent the money back")
    AdminView sendAgain(@PathVariable UUID id) {
        return payouts.sendAgain(id);
    }

    @PostMapping("/admin/payout-files")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createPayoutFile", summary = "Put all transfers that are ready into one list for the bank")
    FileView createFile() {
        return transfers.create();
    }

    @GetMapping(path = "/admin/payout-files/{id}", produces = "text/csv")
    @Operation(operationId = "openPayoutFile", summary = "The list for the bank, with whole account numbers")
    ResponseEntity<byte[]> file(@PathVariable UUID id) {
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", java.nio.charset.StandardCharsets.UTF_8))
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"payouts-" + id.toString().substring(0, 8) + ".csv\"")
                .header(HttpHeaders.CACHE_CONTROL, "no-store").body(transfers.download(id));
    }

    @PostMapping("/admin/payout-files/{id}/paid")
    @Operation(operationId = "confirmPayoutFile", summary = "The bank confirmed all transfers of a list that did not come back")
    FileView filePaid(@PathVariable UUID id, @Valid @RequestBody Confirmation input) {
        return transfers.allPaid(id, input.bankReference());
    }

    @PostMapping("/admin/payout-transfers/{id}/paid")
    @Operation(operationId = "confirmPayoutTransfer", summary = "The bank confirmed one transfer")
    AdminView paid(@PathVariable UUID id, @Valid @RequestBody Confirmation input) {
        return transfers.paid(id, input.bankReference());
    }

    @PostMapping("/admin/payout-transfers/{id}/returned")
    @Operation(operationId = "returnPayoutTransfer", summary = "The bank sent the money back")
    AdminView returned(@PathVariable UUID id, @Valid @RequestBody Return input) {
        return transfers.returned(id, input.reason());
    }
}
