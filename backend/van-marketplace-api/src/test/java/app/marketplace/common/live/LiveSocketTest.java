package app.marketplace.common.live;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import app.marketplace.common.security.SecretBox;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import tools.jackson.databind.json.JsonMapper;

class LiveSocketTest {

    private final SecretBox secrets = mock(SecretBox.class, call -> Integer.toHexString(call.getArgument(0).hashCode()));
    private final LiveTickets tickets = new LiveTickets(secrets);
    private final Map<UUID, String> state = new HashMap<>();
    private final LiveSocket socket = new LiveSocket(tickets, List.of(new LiveSource() {
        @Override
        public String kind() {
            return "van";
        }

        @Override
        public Map<UUID, ?> now(Set<UUID> ids) {
            return state;
        }
    }), JsonMapper.builder().build());

    @Test
    void sendsOnlyChangesAndDisconnectsWhoMayNotLookAnyMore() throws Exception {
        var id = UUID.randomUUID();
        var viewer = connect(tickets.issue("van", id));
        state.put(id, "here");
        socket.send();
        socket.send();
        verify(viewer, times(1)).sendMessage(any());
        state.put(id, "there");
        socket.send();
        verify(viewer).sendMessage(new TextMessage("\"there\""));
        verify(viewer, never()).close(any());
        state.clear();
        socket.send();
        verify(viewer).close(CloseStatus.POLICY_VIOLATION);
    }

    @Test
    void refusesWrongTickets() throws Exception {
        var good = tickets.issue("van", UUID.randomUUID());
        for (var ticket : List.of("", "x", "van.x", good.substring(0, good.length() - 1), good.replaceFirst("van", "car"), tickets.issue("car", UUID.randomUUID()))) {
            verify(connect(ticket)).close(CloseStatus.POLICY_VIOLATION);
        }
        assertThat(tickets.read(good)).isPresent();
    }

    private WebSocketSession connect(String ticket) throws Exception {
        var session = mock(WebSocketSession.class);
        when(session.getId()).thenReturn(UUID.randomUUID().toString());
        when(session.isOpen()).thenReturn(true);
        socket.afterConnectionEstablished(session);
        socket.handleTextMessage(session, new TextMessage(ticket));
        return session;
    }
}
