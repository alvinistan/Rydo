package app.marketplace.common.security;

import java.util.UUID;

/** Tells the login check whether an account may still be used. The users module answers. */
public interface AccountStatus {

    boolean isActive(UUID userId);
}
