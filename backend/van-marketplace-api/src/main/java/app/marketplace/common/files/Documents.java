package app.marketplace.common.files;

import app.marketplace.common.error.ApiException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.multipart.MultipartFile;

/**
 * The papers of one kind of thing, for example of drivers. Companies, drivers and vehicles each keep them in a table of
 * the same shape. Earlier papers stay on record; the newest of each type counts.
 */
public class Documents {

    private static final int MAX_PER_DAY = 60;

    private final JdbcClient jdbc;
    private final PrivateFiles files;
    private final ZoneId zone;
    private final String table;
    private final String parent;

    /** @param table and parent are names from the code, never input */
    public Documents(JdbcClient jdbc, PrivateFiles files, ZoneId zone, String table, String parent) {
        this.jdbc = jdbc;
        this.files = files;
        this.zone = zone;
        this.table = table;
        this.parent = parent;
    }

    public DocumentView add(UUID parentId, String type, MultipartFile file, LocalDate expiresOn, UUID sender) {
        if (expiresOn != null && expiresOn.isBefore(LocalDate.now(zone))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "DOCUMENT_EXPIRED", "This paper has ended already.");
        }
        var today = jdbc.sql("SELECT count(*) FROM " + table + " WHERE uploaded_by = ? AND created_at > now() - interval '1 day'")
                .param(sender).query(Integer.class).single();
        if (today >= MAX_PER_DAY) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS", "Too many files today. Please try again tomorrow.");
        }
        var content = bytes(file);
        var kind = FileKind.of(content);
        var id = jdbc.sql("INSERT INTO " + table + " (" + parent + ", document_type, storage_key, content_type, expires_on, uploaded_by) "
                        + "VALUES (:parent, :type, :key, :contentType, :expires, :sender) RETURNING id")
                .param("parent", parentId).param("type", type).param("key", files.save(table.replace('_', '-'), content))
                .param("contentType", kind.contentType).param("expires", expiresOn, java.sql.Types.DATE).param("sender", sender)
                .query(UUID.class).single();
        return of(parentId).stream().filter(document -> document.id().equals(id)).findFirst().orElseThrow();
    }

    /** The newest paper of each type. */
    public List<DocumentView> of(UUID parentId) {
        var today = LocalDate.now(zone);
        return jdbc.sql("SELECT DISTINCT ON (document_type) id, document_type, content_type, expires_on, status, created_at FROM " + table
                        + " WHERE " + parent + " = ? ORDER BY document_type, created_at DESC, id")
                .param(parentId)
                .query((row, n) -> {
                    var expires = row.getObject("expires_on", LocalDate.class);
                    var status = DocumentView.Status.valueOf(row.getString("status"));
                    return new DocumentView(
                            row.getObject("id", UUID.class), row.getString("document_type"), row.getString("content_type"), expires,
                            expires != null && expires.isBefore(today) && status != DocumentView.Status.REJECTED ? DocumentView.Status.EXPIRED : status,
                            row.getObject("created_at", OffsetDateTime.class).toInstant());
                })
                .list();
    }

    public Set<String> missing(UUID parentId, Collection<String> needed) {
        var there = of(parentId).stream().filter(DocumentView::counts).map(DocumentView::type).collect(Collectors.toSet());
        return needed.stream().filter(type -> !there.contains(type)).collect(Collectors.toCollection(java.util.TreeSet::new));
    }

    /** Papers that were approved and still count on this day. A newer paper that waits does not take them away. */
    public Set<String> valid(UUID parentId, LocalDate day) {
        return Set.copyOf(jdbc.sql("SELECT DISTINCT document_type FROM " + table + " WHERE " + parent
                        + " = ? AND status = 'ACCEPTED' AND (expires_on IS NULL OR expires_on >= ?)")
                .params(parentId, day).query(String.class).list());
    }

    /** An approved paper that ends soon. */
    public record Ending(UUID id, UUID parentId, LocalDate on) {

        /** A name for the reminder: one a month before and one a week before. */
        public String once(LocalDate today) {
            return "paper:" + id + (on.isAfter(today.plusDays(7)) ? ":30" : ":7");
        }
    }

    /** Papers that end in the next 30 days while no newer one is approved. */
    public List<Ending> ending() {
        var today = LocalDate.now(zone);
        return jdbc.sql("SELECT id, parent_id, expires_on AS \"on\" FROM (SELECT DISTINCT ON (" + parent + ", document_type) id, " + parent + " AS parent_id, expires_on FROM " + table
                        + " WHERE status = 'ACCEPTED' ORDER BY " + parent + ", document_type, expires_on DESC NULLS FIRST) x WHERE expires_on BETWEEN ? AND ?")
                .params(today, today.plusDays(30)).query(Ending.class).list();
    }

    /**
     * Marks papers after a check. Only papers that the admin names are accepted, so one that arrived after the admin
     * opened the page is never accepted unseen.
     */
    public void decide(UUID parentId, Collection<UUID> refused, Collection<UUID> accepted) {
        for (var id : refused) {
            var changed = jdbc.sql("UPDATE " + table + " SET status = 'REJECTED' WHERE id = ? AND " + parent + " = ? AND status IN ('PENDING','ACCEPTED')")
                    .params(id, parentId).update();
            if (changed == 0) {
                throw notFound();
            }
        }
        for (var id : accepted) {
            jdbc.sql("UPDATE " + table + " SET status = 'ACCEPTED' WHERE id = ? AND " + parent + " = ? AND status = 'PENDING'")
                    .params(id, parentId).update();
        }
    }

    /** Fails when a paper waits that the admin has not named, because it came while the page was open. */
    public void requireSeen(UUID parentId, Collection<UUID> seen) {
        var unseen = of(parentId).stream().anyMatch(d -> d.status() == DocumentView.Status.PENDING && !seen.contains(d.id()));
        if (unseen) {
            throw new ApiException(HttpStatus.CONFLICT, "NEW_DOCUMENT", "A new paper has arrived. Please load the page again.");
        }
    }

    public String key(UUID parentId, UUID id) {
        return jdbc.sql("SELECT storage_key FROM " + table + " WHERE id = ? AND " + parent + " = ?").params(id, parentId)
                .query(String.class).optional().orElseThrow(Documents::notFound);
    }

    /** The caller has checked that this reader may see the papers of this parent. */
    public ResponseEntity<byte[]> open(UUID parentId, UUID id) {
        return answer(files.read(key(parentId, id)));
    }

    public static ResponseEntity<byte[]> answer(byte[] content) {
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(FileKind.of(content).contentType))
                .cacheControl(CacheControl.noStore())
                .header("Content-Security-Policy", "sandbox; default-src 'none'")
                .body(content);
    }

    public static byte[] bytes(MultipartFile file) {
        try {
            return file.getBytes();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "DOCUMENT_NOT_FOUND", "There is no such document.");
    }
}
