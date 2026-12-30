package app.marketplace.users;

import java.util.UUID;

/** One person, whatever roles they hold. */
public record Account(UUID id, String phone, String email, String fullName, String locale, String status) {

    public boolean isActive() {
        return status.equals("ACTIVE");
    }
}
