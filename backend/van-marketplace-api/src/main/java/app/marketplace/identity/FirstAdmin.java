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

    FirstAdmin(
            StaffLogin staff, @Value("${marketplace.first-admin.email}") String email,
            @Value("${marketplace.first-admin.password}") String password) {
        this.staff = staff;
        this.email = email;
        this.password = password;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (!email.isBlank()) {
            log.info(staff.createFirstAdmin(email, password)
                    ? "The first admin was created. Remove FIRST_ADMIN_EMAIL and FIRST_ADMIN_PASSWORD now."
                    : "An admin exists already, so FIRST_ADMIN_EMAIL was ignored.");
        }
    }
}
