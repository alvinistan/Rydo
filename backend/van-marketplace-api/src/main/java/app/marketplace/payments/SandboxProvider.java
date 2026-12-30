package app.marketplace.payments;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.SecretBox;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

/** For tests only: no money moves. Its messages are signed and go the same way as those of a real provider. */
@Component
@ConditionalOnProperty(name = "marketplace.payments.provider", havingValue = "sandbox")
class SandboxProvider implements PaymentProvider {

    record Message(String body, String signature) {}

    private final SecretBox secrets;
    private final JsonMapper json;

    SandboxProvider(SecretBox secrets, JsonMapper json) {
        this.secrets = secrets;
        this.json = json;
    }

    @Override
    public String name() {
        return "sandbox";
    }

    @Override
    public Checkout start(UUID paymentId, BigDecimal amount) {
        return new Checkout("SANDBOX-" + paymentId, null);
    }

    Message message(UUID paymentId, boolean paid, BigDecimal amount) {
        var body = json.writeValueAsString(new Event(UUID.randomUUID().toString(), paymentId, paid, amount, "LKR"));
        return new Message(body, sign(body));
    }

    @Override
    public Event read(String body, String signature) {
        if (signature == null || !MessageDigest.isEqual(sign(body).getBytes(StandardCharsets.UTF_8), signature.getBytes(StandardCharsets.UTF_8))) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "SIGNATURE_WRONG", "This message is not signed by the payment provider.");
        }
        return json.readValue(body, Event.class);
    }

    @Override
    public Return giveBack(UUID refundId, String paymentReference, BigDecimal amount) {
        return Return.DONE;
    }

    private String sign(String body) {
        return secrets.fingerprint("sandbox-payment:" + body);
    }
}
