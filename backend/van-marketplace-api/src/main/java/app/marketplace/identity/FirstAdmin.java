package app.marketplace.identity;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

/** Without it nobody could log in to a new installation. */
@Component
class FirstAdmin implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(FirstAdmin.class);

    private final StaffLogin staff;
    private final String email;
    private final String password;
    private final boolean recover;

    FirstAdmin(
            StaffLogin staff, @Value("${marketplace.first-admin.email}") String email,
            @Value("${marketplace.first-admin.password}") String password, @Value("${marketplace.first-admin.recover}") boolean recover) {
        this.staff = staff;
        this.email = email;
        this.password = password;
        this.recover = recover;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (recover) {
            staff.recoverAdmin(email, password);
            log.warn("The admin was recovered. Remove FIRST_ADMIN_RECOVER, FIRST_ADMIN_EMAIL and FIRST_ADMIN_PASSWORD now.");
        } else if (!email.isBlank()) {
            log.info(staff.createFirstAdmin(email, password)
                    ? "The first admin was created. Remove FIRST_ADMIN_EMAIL and FIRST_ADMIN_PASSWORD now."
                    : "An admin exists already, so FIRST_ADMIN_EMAIL was ignored.");
        }
    }
}
