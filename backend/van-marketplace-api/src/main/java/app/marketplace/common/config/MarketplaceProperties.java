package app.marketplace.common.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.time.ZoneId;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Deployment settings. The brand is not final, so nothing else may hardcode it. */
@Validated
@ConfigurationProperties("marketplace")
public record MarketplaceProperties(
        @Valid @NotNull Brand brand,
        @NotEmpty List<String> languages,
        @NotBlank String currency,
        @NotNull ZoneId timeZone,
        @NotNull List<String> allowedOrigins) {

    /** Logo URL and support email may be empty until the brand is chosen. */
    public record Brand(@NotBlank String name, String logoUrl, String supportEmail) {}
}
