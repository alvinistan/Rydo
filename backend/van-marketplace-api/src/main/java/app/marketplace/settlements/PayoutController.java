package app.marketplace.settlements;

import app.marketplace.settlements.PayoutDto.AdminView;
import app.marketplace.settlements.PayoutDto.Board;
import app.marketplace.settlements.PayoutDto.Confirmation;
import app.marketplace.settlements.PayoutDto.Detail;
import app.marketplace.settlements.PayoutDto.FileView;
import app.marketplace.settlements.PayoutDto.Hold;
import app.marketplace.settlements.PayoutDto.HoldInput;
import app.marketplace.settlements.PayoutDto.Overview;
import app.marketplace.settlements.PayoutDto.PayoutService;
import app.marketplace.settlements.PayoutDto.Return;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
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
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** A company and a car owner see their own payouts. The paths below /admin are only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Payouts")
class PayoutController {

    private final Payouts payouts;
    private final BankTransfers transfers;
    private final PayoutHolds holds;

    PayoutController(Payouts payouts, BankTransfers transfers, PayoutHolds holds) {
        this.payouts = payouts;
        this.transfers = transfers;
        this.holds = holds;
    }

    @GetMapping("/owner/earnings")
    @Operation(operationId = "getEarnings", summary = "The next payout of my company, what waits for a later one, and earlier payouts")
    Overview mine() {
        return payouts.mine(PayoutService.VAN);
    }

    @GetMapping("/owner/earnings/{id}")
    @Operation(operationId = "getMyPayout", summary = "One statement of my company with its trips")
    Detail mine(@PathVariable UUID id) {
        return payouts.mine(PayoutService.VAN, id);
    }

    @GetMapping("/car-sharing/owner/payouts")
    @Operation(operationId = "getCarPayouts", summary = "The next payout for my shared trips, what waits for a later one, and earlier payouts")
    Overview mineOfCars() {
        return payouts.mine(PayoutService.CAR_SHARING);
    }

    @GetMapping("/car-sharing/owner/payouts/{id}")
    @Operation(operationId = "getMyCarPayout", summary = "One statement of mine with its shared trips")
    Detail mineOfCars(@PathVariable UUID id) {
        return payouts.mine(PayoutService.CAR_SHARING, id);
    }

    @GetMapping("/admin/payouts")
    @Operation(operationId = "listPayouts", summary = "Payout statements, the open ones first, and the lists for the bank")
    Board list(@RequestParam(defaultValue = "VAN") PayoutService service) {
        return new Board(payouts.list(service), transfers.files(service));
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

    @GetMapping("/admin/car-sharing/owners/{id}/payout-holds")
    @Operation(operationId = "listCarPayoutHolds", summary = "When and why the payouts of a car owner were on hold, the newest first")
    List<Hold> holds(@PathVariable UUID id) {
        return holds.of(PayoutService.CAR_SHARING, id);
    }

    @PostMapping("/admin/car-sharing/owners/{id}/payout-holds")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "holdCarPayouts", summary = "Send no money to a car owner while a report is looked at")
    List<Hold> hold(@PathVariable UUID id, @Valid @RequestBody HoldInput input) {
        return holds.place(PayoutService.CAR_SHARING, id, input.reason());
    }

    @PostMapping("/admin/car-sharing/owners/{id}/payout-holds/release")
    @Operation(operationId = "releaseCarPayouts", summary = "Let the payouts of a car owner go on")
    List<Hold> release(@PathVariable UUID id) {
        return holds.release(PayoutService.CAR_SHARING, id);
    }

    @PostMapping("/admin/payout-files")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "createPayoutFile", summary = "Put all transfers of one service that are ready into one list for the bank")
    FileView createFile(@RequestParam(defaultValue = "VAN") PayoutService service) {
        return transfers.create(service);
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
