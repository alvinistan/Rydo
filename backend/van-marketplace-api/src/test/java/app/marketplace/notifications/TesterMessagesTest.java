package app.marketplace.notifications;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import app.marketplace.common.error.ApiException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class TesterMessagesTest {

    private static final String ON_THE_LIST = "+94771234567";

    private Instant now = Instant.parse("2027-01-01T10:00:00Z");

    @TempDir
    Path folder;

    private TesterMessages messages(Path page) {
        var clock = new Clock() {
            @Override
            public ZoneOffset getZone() {
                return ZoneOffset.UTC;
            }

            @Override
            public Clock withZone(java.time.ZoneId zone) {
                return this;
            }

            @Override
            public Instant instant() {
                return now;
            }
        };
        return new TesterMessages(Set.of(ON_THE_LIST), page, clock);
    }

    @Test
    void onlyNumbersOnTheListGetAMessage() throws Exception {
        var page = folder.resolve("index.html");
        var messages = messages(page);
        assertThat(page).content().contains("Test messages");
        messages.send(ON_THE_LIST, "123456 is <your> code");
        assertThatThrownBy(() -> messages.send("+94770000000", "654321 is your code")).isInstanceOf(ApiException.class);
        assertThat(Files.readString(page)).contains("123456 is &lt;your&gt; code", "15:30:00", "ending in 567").doesNotContain(ON_THE_LIST, "654321");
    }

    @Test
    void oldMessagesLeaveThePage() throws Exception {
        var page = folder.resolve("index.html");
        var messages = messages(page);
        messages.send(ON_THE_LIST, "first");
        now = now.plus(Duration.ofMinutes(6));
        messages.send(ON_THE_LIST, "second");
        assertThat(Files.readString(page)).contains("second").doesNotContain("first");
    }

    @Test
    void aWrongNumberInTheListStopsTheServer() {
        assertThatThrownBy(() -> new TesterMessages(Set.of("0771234567"), folder.resolve("x"), Clock.systemUTC())).hasMessageContaining("TESTER_PHONES");
    }
}
