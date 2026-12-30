package app.marketplace.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import app.marketplace.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.transaction.annotation.Transactional;

@IntegrationTest
@Transactional
class FirstAdminTest {

    @Autowired
    StaffLogin staff;

    @Autowired
    JdbcClient jdbc;

    @Test
    void onlyTheFirstAdminIsCreatedThisWay() {
        jdbc.sql("DELETE FROM user_roles WHERE role_code = 'ADMIN'").update();
        assertThatThrownBy(() -> staff.createFirstAdmin("first@example.com", "short")).hasMessageContaining("12");
        assertThat(staff.createFirstAdmin("First@example.com", "a long password")).isTrue();
        assertThat(staff.createFirstAdmin("second@example.com", "a long password")).isFalse();
        assertThat(jdbc.sql("SELECT email FROM users u JOIN user_roles r ON r.user_id = u.id WHERE r.role_code = 'ADMIN'")
                .query(String.class).list()).containsExactly("first@example.com");
    }
}
