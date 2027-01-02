package app.marketplace.support;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Only for the role ADMIN, see SecurityConfig. */
@RestController
@RequestMapping("/api/v1/admin/emergency-phones")
@Tag(name = "Help")
class TeamAlarmController {

    enum Language { en, ta, si }

    @Schema(name = "EmergencyPhone")
    record View(@NotNull UUID id, @NotNull String name, @NotNull String phone, @NotNull Language locale) {}

    @Schema(name = "EmergencyPhoneInput")
    record Input(
            @NotBlank @Size(max = 100) String name, @Schema(example = "+94771234567") @NotNull @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
            @Schema(description = "Of the text message") @NotNull Language locale) {}

    private final TeamAlarm alarm;

    TeamAlarmController(TeamAlarm alarm) {
        this.alarm = alarm;
    }

    @GetMapping
    @Operation(operationId = "listEmergencyPhones", summary = "Phones of the team that get a text message about an emergency")
    List<View> all() {
        return views(alarm.phones());
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addEmergencyPhone", summary = "Add a phone of the team")
    List<View> add(@Valid @RequestBody Input input) {
        return views(alarm.add(input.name(), input.phone(), input.locale().name()));
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "removeEmergencyPhone", summary = "Take a phone off the list")
    void remove(@PathVariable UUID id) {
        alarm.remove(id);
    }

    private static List<View> views(List<TeamAlarm.Phone> phones) {
        return phones.stream().map(one -> new View(one.id(), one.name(), one.phone(), Language.valueOf(one.locale()))).toList();
    }
}
