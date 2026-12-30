package app.marketplace.common.security;

import java.util.UUID;
import org.springframework.security.core.context.SecurityContextHolder;

/** Who sent the request that is being handled. */
public final class CurrentUser {

    private CurrentUser() {}

    public static UUID id() {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null) {
            throw new IllegalStateException("No user is logged in");
        }
        return UUID.fromString(authentication.getName());
    }
}
