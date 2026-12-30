package app.marketplace.identity;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class TotpTest {

    private static final byte[] SECRET = "12345678901234567890".getBytes(StandardCharsets.US_ASCII);

    /** The examples of RFC 6238, last six digits. */
    @ParameterizedTest
    @CsvSource({"59,287082", "1111111109,081804", "1111111111,050471", "1234567890,005924", "2000000000,279037"})
    void codesMatchTheStandard(long seconds, String code) {
        assertThat(Totp.code(SECRET, seconds / 30)).isEqualTo(code);
    }

    @Test
    void oneStepOfClockErrorIsAcceptedButNoCodeTwice() {
        var now = Instant.ofEpochSecond(1234567890);
        var step = now.getEpochSecond() / 30;
        assertThat(Totp.matchingStep(SECRET, "005924", now.plusSeconds(30), 0)).hasValue(step);
        assertThat(Totp.matchingStep(SECRET, "005924", now.plusSeconds(60), 0)).isEmpty();
        assertThat(Totp.matchingStep(SECRET, "005924", now, step)).isEmpty();
    }

    @Test
    void secretsAreWrittenTheWayAuthenticatorAppsReadThem() {
        assertThat(Totp.base32(SECRET)).isEqualTo("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ");
    }
}
