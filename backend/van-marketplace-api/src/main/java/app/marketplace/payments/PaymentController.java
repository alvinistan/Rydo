package app.marketplace.payments;

import app.marketplace.payments.PaymentDto.Input;
import app.marketplace.payments.PaymentDto.TestResult;
import app.marketplace.payments.PaymentDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/payments")
@Tag(name = "Payments")
class PaymentController {

    private final Payments payments;

    PaymentController(Payments payments) {
        this.payments = payments;
    }

    @PostMapping("/initialize")
    @Operation(operationId = "startPayment", summary = "Start the online payment of an own booking or of an extra charge that was approved")
    View initialize(@Valid @RequestBody Input input) {
        return payments.initialize(input.bookingId(), input.chargeId(), input.transferNotice());
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getPayment", summary = "State of an own payment")
    View get(@PathVariable UUID id) {
        return payments.get(id);
    }

    @PostMapping("/{id}/test-result")
    @Operation(operationId = "finishTestPayment", summary = "Only without a real provider: decide how the test payment ends")
    View testResult(@PathVariable UUID id, @Valid @RequestBody TestResult result) {
        return payments.testResult(id, result.paid());
    }

    @PostMapping("/webhooks/{provider}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "receivePaymentMessage", summary = "Signed messages of the payment provider")
    void receive(@PathVariable String provider, @RequestBody String body, @RequestHeader(name = "X-Signature", required = false) String signature) {
        payments.receive(provider, body, signature);
    }
}
