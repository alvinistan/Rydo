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

    @Test
    void anAdminWhoLostTheAuthenticatorCanBeRecoveredFromTheServer() {
        jdbc.sql("DELETE FROM user_roles WHERE role_code = 'ADMIN'").update();
        staff.createFirstAdmin("first@example.com", "a long password");
        staff.login("first@example.com", "a long password", null);
        assertThatThrownBy(() -> staff.recoverAdmin("other@example.com", "a new long password")).hasMessageContaining("no admin");
        staff.recoverAdmin("first@example.com", "a new long password");
        assertThat(jdbc.sql("SELECT count(*) FROM second_factors s JOIN users u ON u.id = s.user_id WHERE u.email = 'first@example.com'")
                .query(Integer.class).single()).isZero();
        assertThatThrownBy(() -> staff.login("first@example.com", "a long password", null)).hasMessageContaining("wrong");
        assertThat(staff.login("first@example.com", "a new long password", null).setupSecret()).isNotBlank();
    }
}
