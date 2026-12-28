package app.marketplace.common.config;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.Duration;
import java.util.List;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Tag(name = "Configuration")
class ConfigController {

    private final PublicConfig config;

    ConfigController(MarketplaceProperties properties) {
        var brand = properties.brand();
        config = new PublicConfig(
                brand.name(),
                blankToNull(brand.logoUrl()),
                blankToNull(brand.supportEmail()),
                properties.languages(),
                properties.currency(),
                properties.timeZone().getId());
    }

    @GetMapping("/api/v1/config")
    @Operation(operationId = "getConfig", summary = "Public settings that every app loads at start")
    ResponseEntity<PublicConfig> get() {
        return ResponseEntity.ok().cacheControl(CacheControl.maxAge(Duration.ofMinutes(5)).cachePublic()).body(config);
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value;
    }

    record PublicConfig(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED) String brandName,
            String logoUrl,
            String supportEmail,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, example = "[\"en\",\"ta\",\"si\"]") List<String> languages,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, example = "LKR") String currency,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, example = "Asia/Colombo") String timeZone) {}
}
