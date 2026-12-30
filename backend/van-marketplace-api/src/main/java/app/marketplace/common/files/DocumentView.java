package app.marketplace.common.files;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Schema(name = "Document")
public record DocumentView(
        @NotNull UUID id, @NotNull String type, @NotNull String contentType, LocalDate expiresOn, @NotNull Status status,
        @NotNull Instant sentAt) {

    @Schema(name = "DocumentStatus")
    public enum Status { PENDING, ACCEPTED, REJECTED, EXPIRED }

    /** Sent, not refused and still valid. */
    public boolean counts() {
        return status == Status.PENDING || status == Status.ACCEPTED;
    }
}
