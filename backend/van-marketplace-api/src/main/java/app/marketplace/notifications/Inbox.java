package app.marketplace.notifications;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.users.Accounts;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import tools.jackson.databind.json.JsonMapper;

/**
 * What the apps show under the bell. A notification is saved together with the change that it tells about, and its text message
 * goes out after that. A text message that cannot be sent never undoes the change.
 */
@Service
@Transactional
class Inbox {

    private static final Logger log = LoggerFactory.getLogger(Inbox.class);
    private static final int MOST_SHOWN = 100;

    private final JdbcClient jdbc;
    private final JsonMapper json;
    private final Accounts accounts;
    private final SmsSender sms;
    private final int keepDays;

    Inbox(JdbcClient jdbc, JsonMapper json, Accounts accounts, SmsSender sms, @Value("${marketplace.notifications.keep-days}") int keepDays) {
        this.jdbc = jdbc;
        this.json = json;
        this.accounts = accounts;
        this.sms = sms;
        this.keepDays = keepDays;
    }

    /**
     * @param once a name for something that is told only once, or null
     * @param alsoSms also as a text message, in the language of the person
     */
    @Transactional(propagation = Propagation.MANDATORY)
    void tell(UUID userId, NotificationDto.Audience audience, String code, Map<String, Texts.Text> texts, NotificationDto.Link link, UUID linkId, String once, boolean alsoSms) {
        var saved = jdbc.sql("""
                INSERT INTO notifications (user_id, audience, code, texts, link, link_id, dedupe_key)
                VALUES (:user, :audience, :code, :texts::jsonb, :link, :linkId, :once) ON CONFLICT (user_id, dedupe_key) DO NOTHING
                """).param("user", userId).param("audience", audience.name()).param("code", code).param("texts", json.writeValueAsString(texts))
                .param("link", link == null ? null : link.name()).param("linkId", linkId, java.sql.Types.OTHER).param("once", once).update();
        if (saved == 1 && alsoSms) {
            accounts.find(userId).ifPresent(user -> sms(user.phone(), texts.get(user.locale()).text()));
        }
    }

    /** Goes out when the change is saved, or not at all. */
    void sms(String phone, String text) {
        if (phone == null) {
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                try {
                    sms.send(phone, text);
                } catch (ApiException e) {
                    log.warn("A text message was not sent: {}", e.code());
                } catch (RuntimeException e) {
                    log.warn("A text message was not sent", e);
                }
            }
        });
    }

    /** Without the old messages about price offers, which the app no longer has. They go like all others when they are old enough. */
    @Transactional(readOnly = true)
    List<NotificationDto.View> newest(Collection<NotificationDto.Audience> audiences, String language) {
        return jdbc.sql("""
                SELECT id, audience, code, texts -> :language ->> 'title' AS title, texts -> :language ->> 'text' AS text, link, link_id, created_at, read_at IS NOT NULL AS read
                FROM notifications WHERE user_id = :user AND audience IN (:audiences) AND link IS DISTINCT FROM 'CAR_OFFERS' ORDER BY created_at DESC, id LIMIT :most
                """).param("language", language).param("user", CurrentUser.id()).param("audiences", names(audiences)).param("most", MOST_SHOWN)
                .query(NotificationDto.View.class).list();
    }

    @Transactional(readOnly = true)
    int unread(Collection<NotificationDto.Audience> audiences) {
        return jdbc.sql("SELECT count(*) FROM notifications WHERE user_id = ? AND read_at IS NULL AND audience = ANY (?) AND link IS DISTINCT FROM 'CAR_OFFERS'")
                .params(CurrentUser.id(), names(audiences).toArray(String[]::new)).query(Integer.class).single();
    }

    /** @param until the newest one that the person has seen, so that one that arrives now stays unread */
    void read(Collection<NotificationDto.Audience> audiences, Instant until) {
        jdbc.sql("UPDATE notifications SET read_at = now() WHERE user_id = :user AND read_at IS NULL AND audience IN (:audiences) AND created_at <= :until")
                .param("user", CurrentUser.id()).param("audiences", names(audiences)).param("until", OffsetDateTime.ofInstant(until, ZoneOffset.UTC)).update();
    }

    @Scheduled(fixedDelay = 3_600_000, initialDelay = 210_000)
    public void removeOld() {
        jdbc.sql("DELETE FROM notifications WHERE created_at < now() - make_interval(days => ?)").param(keepDays).update();
    }

    private static List<String> names(Collection<NotificationDto.Audience> audiences) {
        return audiences.stream().map(Enum::name).distinct().toList();
    }
}
