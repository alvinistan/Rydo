package app.marketplace.common.config;

import java.time.Clock;
import org.springframework.boot.validation.autoconfigure.ValidationConfigurationCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** "Today" and "the past" in checks of input are those of Sri Lanka. A server on UTC is a day behind until 5:30 in the morning. */
@Configuration(proxyBeanMethods = false)
class ValidationClock {

    @Bean
    ValidationConfigurationCustomizer validationClockCustomizer(MarketplaceProperties properties) {
        return configuration -> configuration.clockProvider(() -> Clock.system(properties.timeZone()));
    }
}
