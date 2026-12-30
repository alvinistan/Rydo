package app.marketplace.identity;

import app.marketplace.common.security.RoleGrants;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Other modules may give only the roles of customers. Staff roles are given on the staff page. */
@Component
class Roles implements RoleGrants {

    private static final Set<String> OPEN = Set.of("OWNER", "DRIVER");

    private final JdbcClient jdbc;

    Roles(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    @Transactional
    public void grant(UUID userId, String role) {
        check(role);
        jdbc.sql("INSERT INTO user_roles (user_id, role_code) VALUES (?, ?) ON CONFLICT DO NOTHING").params(userId, role).update();
    }

    @Override
    @Transactional
    public void withdraw(UUID userId, String role) {
        check(role);
        jdbc.sql("DELETE FROM user_roles WHERE user_id = ? AND role_code = ?").params(userId, role).update();
    }

    private static void check(String role) {
        if (!OPEN.contains(role)) {
            throw new IllegalArgumentException(role + " cannot be given here");
        }
    }
}
