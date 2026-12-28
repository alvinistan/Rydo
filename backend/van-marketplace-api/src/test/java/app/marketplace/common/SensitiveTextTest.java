package app.marketplace.common;

import static org.assertj.core.api.Assertions.assertThat;

import app.marketplace.common.logging.SensitiveText;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;

class SensitiveTextTest {

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "call +94771234567 now|call [phone ..67] now",
        "0771234567|[phone ..67]",
        "077 123 4567|[phone ..67]",
        "nic 901234567V|nic [nic]",
        "nic 199012345678|nic [nic]",
        "from a.b@example.com|from [email]@example.com",
        "Authorization: Bearer abc.def-1|Authorization: Bearer [token]",
        "jwt eyJhbGciOi.eyJzdWIi.sig_1|jwt [token]",
    })
    void hidesPersonalData(String text, String expected) {
        assertThat(SensitiveText.mask(text)).isEqualTo(expected);
    }

    @ParameterizedTest
    @ValueSource(strings = {"LKR 65000.00", "2027-03-01T17:30:00Z", "0f0e0771-2345-4678-9012-0771234567ab", "14 seats"})
    void leavesOrdinaryTextAlone(String text) {
        assertThat(SensitiveText.mask(text)).isEqualTo(text);
    }

    @Test
    void acceptsNull() {
        assertThat(SensitiveText.mask(null)).isNull();
    }
}
