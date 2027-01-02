package app.marketplace.identity;

import app.marketplace.common.security.CurrentUser;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/staff")
@Tag(name = "Staff, admin")
class StaffController {

    private static final String CODE = "[0-9]{6}";

    @Schema(name = "StaffMember")
    record Member(
            @NotNull UUID id, String name, @NotNull String email, @Schema(description = "INVITED: no password yet. EXPIRED: needs a new link") @NotNull StaffAccounts.State state,
            @Schema(description = "Until when the link works") Instant invitedUntil, Instant lastLogin, @NotNull Instant since, @NotNull Boolean you) {}

    @Schema(name = "StaffInvitation")
    record Invitation(
            @NotBlank @Size(max = 100) String name, @NotBlank @Email @Size(max = 200) String email,
            @Schema(description = "From the authenticator app of the admin who is logged in") @NotNull @Pattern(regexp = CODE) String code) {}

    @Schema(name = "StaffConfirmation")
    record Confirmation(@Schema(description = "From the authenticator app of the admin who is logged in") @NotNull @Pattern(regexp = CODE) String code) {}

    @Schema(name = "StaffLink", description = "The secret is shown only this once. Whoever has it can choose the password")
    record Link(@NotNull String token, @NotNull Instant validUntil) {}

    private final StaffAccounts staff;

    StaffController(StaffAccounts staff) {
        this.staff = staff;
    }

    @GetMapping
    @Operation(operationId = "listStaff", summary = "Everybody who can use the admin website")
    List<Member> all() {
        var me = CurrentUser.id();
        return staff.all().stream().map(one -> new Member(
                one.id(), one.name(), one.email(), one.state(), one.state() == StaffAccounts.State.INVITED ? one.invitedUntil() : null, one.lastLogin(), one.since(),
                one.id().equals(me))).toList();
    }

    @PostMapping
    @Operation(operationId = "inviteStaff", summary = "Add a colleague. The answer has a link for choosing the password")
    ResponseEntity<Link> invite(@Valid @RequestBody Invitation input) {
        return once(staff.invite(input.name(), input.email(), input.code()));
    }

    @PostMapping("/{id}/link")
    @Operation(operationId = "renewStaffLink", summary = "A new link for a colleague who lost the password or the authenticator app. The old login ends")
    ResponseEntity<Link> link(@PathVariable UUID id, @Valid @RequestBody Confirmation input) {
        return once(staff.newLink(id, input.code()));
    }

    @PostMapping("/{id}/remove")
    @Operation(operationId = "removeStaff", summary = "End the access of a colleague at once. What the colleague did stays in the audit log")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void remove(@PathVariable UUID id, @Valid @RequestBody Confirmation input) {
        staff.remove(id, input.code());
    }

    private static ResponseEntity<Link> once(StaffAccounts.Link link) {
        return ResponseEntity.ok().header(HttpHeaders.CACHE_CONTROL, "no-store").body(new Link(link.token(), link.validUntil()));
    }
}
