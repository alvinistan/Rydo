package app.marketplace.notifications;

import app.marketplace.common.error.ApiException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.web.util.HtmlUtils;

/**
 * Text messages of a private test server. Nothing is sent: a page shows the newest messages, and only numbers on a list get any,
 * so nobody else can log in. The web server must give this page to testers only, because whoever reads a code can use it.
 */
class TesterMessages implements SmsSender {

    private static final Duration SHOWN_FOR = Duration.ofMinutes(5);
    private static final int MOST = 50;
    private static final DateTimeFormatter TIME = DateTimeFormatter.ofPattern("HH:mm:ss").withZone(ZoneId.of("Asia/Colombo"));

    private record Message(Instant at, String phone, String text) {}

    private final Set<String> phones;
    private final Path page;
    private final Clock clock;
    private final Deque<Message> newest = new ArrayDeque<>();

    TesterMessages(Set<String> phones, Path page, Clock clock) {
        for (var phone : phones) {
            if (!phone.matches("\\+947\\d{8}")) {
                throw new IllegalStateException("TESTER_PHONES must look like +94771234567, separated by commas");
            }
        }
        this.phones = phones;
        this.page = page;
        this.clock = clock;
        write();
    }

    @Override
    public synchronized void send(String phone, String text) {
        if (!phones.contains(phone)) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "SMS_NOT_AVAILABLE", "This number is not on the list of testers.");
        }
        newest.addFirst(new Message(clock.instant(), phone, text));
        write();
    }

    private void write() {
        newest.removeIf(message -> message.at().isBefore(clock.instant().minus(SHOWN_FOR)));
        while (newest.size() > MOST) {
            newest.removeLast();
        }
        var rows = new StringBuilder();
        for (var message : newest) {
            rows.append("<li><b>").append(TIME.format(message.at())).append(" \u00b7 number ending in ")
                    .append(message.phone().substring(message.phone().length() - 3)).append("</b><br>")
                    .append(HtmlUtils.htmlEscape(message.text())).append("</li>\n");
        }
        var html = """
                <!doctype html>
                <html lang="en">
                <head>
                <meta charset="utf-8">
                <meta name="viewport" content="width=device-width, initial-scale=1">
                <meta http-equiv="refresh" content="5">
                <meta name="robots" content="noindex">
                <title>Test messages</title>
                <style>body{font:18px/1.5 sans-serif;max-width:36rem;margin:2rem auto;padding:0 1rem;color:#12233f}li{margin:1rem 0}ul{list-style:none;padding:0}</style>
                </head>
                <body>
                <h1>Test messages</h1>
                <p>These messages are not sent to a phone. The page looks for new ones every 5 seconds and shows those of about the last 5 minutes.</p>
                <ul>
                %s</ul>
                </body>
                </html>
                """.formatted(rows);
        try {
            // In one step, so that nobody reads half a page.
            var next = page.resolveSibling(page.getFileName() + ".next");
            Files.writeString(next, html);
            Files.move(next, page, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
