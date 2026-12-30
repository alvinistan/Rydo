package app.marketplace.common.security;

import java.util.List;
import java.util.UUID;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/** Who sent the request that is being handled. */
public final class CurrentUser {

    private CurrentUser() {}

    public static UUID id() {
        return UUID.fromString(authentication().getName());
    }

    /** The roles that count in this session. */
    public static List<String> roles() {
        return authentication().getAuthorities().stream()
                .map(authority -> authority.getAuthority())
                .filter(name -> name.startsWith("ROLE_"))
                .map(name -> name.substring("ROLE_".length()))
                .sorted()
                .toList();
    }

    private static Authentication authentication() {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null) {
            throw new IllegalStateException("No user is logged in");
        }
        return authentication;
    }
}
