package app.marketplace.notifications;

import app.marketplace.common.error.ApiException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.time.Clock;
import java.util.Set;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;

@Configuration
class SmsConfig {

    @Bean
    SmsSender smsSender(
            @Value("${marketplace.sms.provider}") String provider, @Value("${marketplace.sms.file}") Path file,
            @Value("${marketplace.sms.tester-phones}") Set<String> testers) {
        return switch (provider) {
            case "none" -> (phone, text) -> {
                throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "SMS_NOT_AVAILABLE", "Text messages cannot be sent now.");
            };
            case "file" -> {
                LoggerFactory.getLogger(SmsConfig.class).warn("Text messages are written to {} and not sent.", file);
                yield (phone, text) -> append(file, phone + "\t" + text + "\n");
            }
            case "testers" -> new TesterMessages(testers, file, Clock.systemUTC());
            default -> throw new IllegalStateException("Unknown SMS_PROVIDER: " + provider);
        };
    }

    private static void append(Path file, String line) {
        try {
            Files.writeString(file, line, StandardOpenOption.CREATE, StandardOpenOption.APPEND);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
