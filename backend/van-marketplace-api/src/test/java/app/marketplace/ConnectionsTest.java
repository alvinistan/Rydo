package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zaxxer.hikari.HikariDataSource;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;

/** A request that keeps its database connection stops the whole server after a few calls. */
class ConnectionsTest extends CompanySteps {

    @Autowired
    private HikariDataSource connections;

    @ParameterizedTest
    @ValueSource(strings = {"/api/v1/scheduled-services", "/api/v1/car-sharing/owner/plans"})
    void aListGivesItsConnectionBack(String path) throws Exception {
        approvedCompany(owner);
        int before = connections.getHikariPoolMXBean().getActiveConnections();
        as(owner, get(path)).andExpect(status().isOk());
        assertThat(connections.getHikariPoolMXBean().getActiveConnections()).isLessThanOrEqualTo(before);
    }

    /** JdbcClient keeps the connection of a stream until somebody closes it. A list does not have that problem. */
    @Test
    void noQueryIsReadAsAnOpenStream() throws IOException {
        // Possessive, because the plain form recurses for every character and a long query overflows the stack.
        var inner = "[^()]*+";
        for (var depth = 0; depth < 4; depth++) {
            inner = "(?:[^()]++|\\(" + inner + "\\))*+";
        }
        var open = Pattern.compile("\\.query\\(" + inner + "\\)\\s*\\.stream\\(\\)");
        assertThat(open.matcher("jdbc.sql(x).query((row, n) -> of(row.get(\"a\"))).stream()").find()).isTrue();
        assertThat(open.matcher("jdbc.sql(x).query(A.class).list().stream()").find()).isFalse();
        try (var files = Files.walk(Path.of("src/main/java"))) {
            assertThat(files.filter(file -> file.toString().endsWith(".java"))).allSatisfy(file -> assertThat(open.matcher(Files.readString(file)).find()).isFalse());
        }
    }
}
