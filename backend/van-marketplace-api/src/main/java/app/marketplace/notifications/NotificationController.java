package app.marketplace.notifications;

import app.marketplace.notifications.NotificationDto.Audience;
import app.marketplace.notifications.NotificationDto.ReadInput;
import app.marketplace.notifications.NotificationDto.Unread;
import app.marketplace.notifications.NotificationDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Everybody sees only what was told to them. */
@RestController
@RequestMapping("/api/v1/notifications")
@Tag(name = "Notifications")
class NotificationController {

    private final Inbox inbox;

    NotificationController(Inbox inbox) {
        this.inbox = inbox;
    }

    @GetMapping
    @Operation(operationId = "listNotifications", summary = "The newest 100, in the language that is asked for")
    List<View> list(@RequestParam @NotEmpty List<Audience> audience, @RequestParam @Pattern(regexp = "en|ta|si") String language) {
        return inbox.newest(audience, language);
    }

    @GetMapping("/unread")
    @Operation(operationId = "countUnreadNotifications", summary = "How many are new")
    Unread unread(@RequestParam @NotEmpty List<Audience> audience) {
        return new Unread(inbox.unread(audience));
    }

    @PostMapping("/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "readNotifications", summary = "The person has seen them")
    void read(@Valid @RequestBody ReadInput input) {
        inbox.read(input.audiences(), input.until());
    }
}
