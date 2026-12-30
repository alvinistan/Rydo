package app.marketplace.common.security;

import java.util.UUID;

/** Gives a role to an account, for example OWNER when a company registers. The identity module answers. */
public interface RoleGrants {

    void grant(UUID userId, String role);

    void withdraw(UUID userId, String role);
}
