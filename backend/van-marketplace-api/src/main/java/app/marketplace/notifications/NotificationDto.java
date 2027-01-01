package app.marketplace.notifications;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

final class NotificationDto {

    private NotificationDto() {}

    /** For which part of a person's life it is. One account can be all of them. */
    @Schema(name = "NotificationAudience", enumAsRef = true)
    enum Audience { PASSENGER, COMPANY, DRIVER, CAR_OWNER }

    /** What to open. */
    @Schema(name = "NotificationLink", enumAsRef = true)
    enum Link {
        BOOKING, HIRE_REQUEST, CAR_BOOKINGS, CAR_OFFERS, CAR_TRIPS, CAR_TRIP, CAR_REVIEWS, CAR_MESSAGES, CAR_REGISTRATION, TRIP, HIRE_LEADS, EARNINGS, COMPANY, BANK_ACCOUNT, DRIVER, VEHICLE, DRIVER_TRIP, DRIVER_PAPERS, HELP
    }

    @Schema(name = "Notification")
    record View(
            @NotNull UUID id, @NotNull Audience audience, @NotNull String code, @NotNull String title, @NotNull String text, Link link,
            @Schema(description = "Of the thing to open. Empty for a list") UUID linkId, @NotNull Instant createdAt, @NotNull Boolean read) {}

    @Schema(name = "UnreadNotifications")
    record Unread(@NotNull Integer count) {}

    @Schema(name = "NotificationsReadInput")
    record ReadInput(@NotEmpty List<@NotNull Audience> audiences, @NotNull @Schema(description = "When the newest one on the screen was created") Instant until) {}
}
