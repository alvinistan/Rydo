package app.marketplace.common;

import app.marketplace.common.error.ApiException;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import org.springframework.http.HttpStatus;

/** Words that the checks of companies, drivers and vehicles share. */
public final class Checks {

    private Checks() {}

    @Schema(name = "VerificationStatus")
    public enum Status {
        DRAFT, PENDING, MORE_INFO, VERIFIED, REJECTED;

        /** The person may still change what they entered. */
        public boolean isOpen() {
            return this == DRAFT || this == MORE_INFO || this == REJECTED;
        }
    }

    @Schema(name = "CheckDecision")
    public enum Decision { APPROVE, MORE_INFO, REJECT }

    @Schema(name = "CheckHistoryEntry")
    public record HistoryEntry(String fromStatus, @NotNull String toStatus, String reason, String decidedBy, @NotNull Instant at) {}

    public static void requirePossible(boolean possible) {
        if (!possible) {
            throw new ApiException(
                    HttpStatus.CONFLICT, "DECISION_NOT_POSSIBLE", "This decision does not fit the present state. Please load the page again.");
        }
    }

    public static void requireMessage(String message) {
        if (message == null || message.isBlank()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "MESSAGE_NEEDED", "Write why, so that the person knows what to do.");
        }
    }

    /** How many wait for a check, and since when the first one does. */
    @Schema(name = "WaitingChecks")
    public record Waiting(@NotNull Integer count, Instant oldest) {}
}
