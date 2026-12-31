package app.marketplace.common.live;

import app.marketplace.common.config.MarketplaceProperties;
import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import tools.jackson.databind.json.JsonMapper;

/**
 * Sends changes to everybody who looks at something. The first message of an app is its ticket. Each server reads the present state for its own
 * viewers from the database every few seconds, so several servers need not talk to each other, and whoever may not look any more is
 * disconnected at the next reading.
 */
@Component
public class LiveSocket extends TextWebSocketHandler {

    static final String PATH = "/api/v1/live";

    private static final Logger log = LoggerFactory.getLogger(LiveSocket.class);
    private static final Duration PATIENCE = Duration.ofSeconds(10);
    private static final int MOST = 5_000;

    private static final class Viewer {
        final WebSocketSession session;
        final Instant since = Instant.now();
        volatile LiveTickets.Subject subject;
        String last;

        Viewer(WebSocketSession session) {
            this.session = session;
        }
    }

    private final Map<String, Viewer> viewers = new ConcurrentHashMap<>();
    private final LiveTickets tickets;
    private final Map<String, LiveSource> sources;
    private final JsonMapper json;

    LiveSocket(LiveTickets tickets, List<LiveSource> sources, JsonMapper json) {
        this.tickets = tickets;
        this.sources = sources.stream().collect(Collectors.toMap(LiveSource::kind, source -> source));
        this.json = json;
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession session) throws IOException {
        if (viewers.size() >= MOST) {
            session.close(CloseStatus.SERVICE_OVERLOAD);
            return;
        }
        session.setTextMessageSizeLimit(512);
        viewers.put(session.getId(), new Viewer(new ConcurrentWebSocketSessionDecorator(session, 5_000, 64 * 1024)));
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        var viewer = viewers.get(session.getId());
        if (viewer == null || viewer.subject != null) {
            return;
        }
        viewer.subject = tickets.read(message.getPayload()).filter(subject -> sources.containsKey(subject.kind())).orElse(null);
        if (viewer.subject == null) {
            close(viewer);
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        viewers.remove(session.getId());
    }

    @Scheduled(fixedDelay = 2_000)
    void send() {
        var late = Instant.now().minus(PATIENCE);
        viewers.values().stream().filter(viewer -> viewer.subject == null && viewer.since.isBefore(late)).forEach(this::close);
        viewers.values().stream().filter(viewer -> viewer.subject != null).collect(Collectors.groupingBy(viewer -> viewer.subject.kind())).forEach((kind, group) -> {
            try {
                var now = sources.get(kind).now(group.stream().map(viewer -> viewer.subject.id()).collect(Collectors.toSet()));
                group.forEach(viewer -> tell(viewer, now.get(viewer.subject.id())));
            } catch (RuntimeException e) {
                log.warn("The live state of {} could not be read", kind, e);
            }
        });
    }

    private void tell(Viewer viewer, Object state) {
        if (state == null) {
            close(viewer);
            return;
        }
        var text = json.writeValueAsString(state);
        if (text.equals(viewer.last)) {
            return;
        }
        try {
            viewer.session.sendMessage(new TextMessage(text));
            viewer.last = text;
        } catch (IOException | RuntimeException e) {
            close(viewer);
        }
    }

    private void close(Viewer viewer) {
        viewers.remove(viewer.session.getId());
        try {
            viewer.session.close(CloseStatus.POLICY_VIOLATION);
        } catch (IOException | RuntimeException e) {
            log.debug("A live connection was gone already");
        }
    }

    @Configuration
    @EnableWebSocket
    static class Setup implements WebSocketConfigurer {

        private final LiveSocket socket;
        private final MarketplaceProperties properties;

        Setup(LiveSocket socket, MarketplaceProperties properties) {
            this.socket = socket;
            this.properties = properties;
        }

        @Override
        public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
            registry.addHandler(socket, PATH).setAllowedOrigins(properties.allowedOrigins().toArray(String[]::new));
        }
    }
}
