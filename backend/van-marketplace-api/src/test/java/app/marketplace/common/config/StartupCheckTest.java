package app.marketplace.common.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;

class StartupCheckTest {

    @Test
    void developmentMayUseItsDefaults() {
        assertThat(new StartupCheck(new MockEnvironment().withProperty("marketplace.environment", "development")).problems()).isEmpty();
    }

    @Test
    void aServerWithDevelopmentSettingsDoesNotStart() {
        var settings = new MockEnvironment()
                .withProperty("marketplace.environment", "production")
                .withProperty("spring.datasource.password", "marketplace")
                .withProperty("marketplace.sms.provider", "file")
                .withProperty("marketplace.payments.provider", "sandbox")
                .withProperty("marketplace.files.directory", "/tmp/files")
                .withProperty("springdoc.api-docs.enabled", "true")
                .withProperty("marketplace.website", "http://localhost:5173")
                .withProperty("marketplace.allowed-origins", "http://localhost:5173");
        assertThat(new StartupCheck(settings).problems()).hasSize(9);
        assertThatThrownBy(() -> new StartupCheck(settings).afterPropertiesSet()).hasMessageContaining("TOKEN_SECRET");
    }

    @Test
    void theTestLoginIsForTestServersOnly() {
        var settings = complete("staging").withProperty("marketplace.sms.provider", "testers");
        assertThat(new StartupCheck(settings).problems()).containsExactly("TESTER_PHONES is missing, so nobody could log in");
        settings.withProperty("marketplace.sms.tester-phones", "+94771234567");
        assertThat(new StartupCheck(settings).problems()).isEmpty();
        settings.withProperty("marketplace.environment", "production");
        assertThat(new StartupCheck(settings).problems()).containsExactly("SMS_PROVIDER=testers would show login codes on a page");
    }

    @Test
    void aCompleteServerStarts() {
        assertThat(new StartupCheck(complete("production")).problems()).isEmpty();
    }

    private static MockEnvironment complete(String name) {
        return new MockEnvironment()
                .withProperty("marketplace.environment", name)
                .withProperty("marketplace.security.token-secret", "x".repeat(32))
                .withProperty("marketplace.security.data-key", "y".repeat(32))
                .withProperty("spring.datasource.password", "a-real-one")
                .withProperty("marketplace.sms.provider", "none")
                .withProperty("springdoc.api-docs.enabled", "false")
                .withProperty("marketplace.website", "https://www.example.lk")
                .withProperty("marketplace.allowed-origins", "https://www.example.lk");
    }
}
