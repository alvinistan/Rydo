package app.marketplace.users;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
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
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/me")
@Tag(name = "My account")
class MeController {

    private final Accounts accounts;

    MeController(Accounts accounts) {
        this.accounts = accounts;
    }

    @GetMapping
    @Operation(operationId = "getMe", summary = "The account that is logged in")
    MeView get() {
        return view(accounts.find(CurrentUser.id()).orElseThrow(
                () -> new ApiException(HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "Please log in.")));
    }

    @PutMapping
    @Operation(operationId = "updateMe", summary = "Change the own name and language")
    MeView update(@Valid @RequestBody MeInput input) {
        return view(accounts.update(CurrentUser.id(), input.fullName().trim(), input.locale()));
    }

    private static MeView view(Account account) {
        return new MeView(account.id(), account.phone(), account.email(), account.fullName(), account.locale(), CurrentUser.roles());
    }

    @Schema(name = "Me")
    record MeView(
            @NotNull UUID id, String phone, String email, String fullName, @NotNull String locale, @NotNull List<String> roles) {}

    @Schema(name = "MeInput")
    record MeInput(@NotBlank @Size(max = 100) String fullName, @NotNull @Pattern(regexp = "en|ta|si") String locale) {}
}
