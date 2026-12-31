package app.marketplace.common.audit;

import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;

/**
 * What the entries of the audit log are about, in words. Each module gives the names of its own records, so that the
 * page with the log does not read the tables of other modules.
 *
 * @param types    the entity types of the entries
 * @param records  a table, or a join, of this module, with the id as {@code r.id}
 * @param name     the SQL of the name
 * @param searched the SQL of a condition on {@code :text}, a pattern for ILIKE, and {@code :digits}, the end of a phone number or null. Null when nobody searches for it
 */
public record AuditNames(JdbcClient jdbc, Set<String> types, String records, String name, String searched) {

    private static final int MOST_FOUND = 500;

    private record Named(UUID id, String name) {}

    public Map<UUID, String> of(Collection<UUID> ids) {
        var names = new HashMap<UUID, String>();
        if (!ids.isEmpty()) {
            jdbc.sql("SELECT r.id, " + name + " AS name FROM " + records + " WHERE r.id IN (:ids)").param("ids", ids).query(Named.class).list()
                    .forEach(one -> names.put(one.id(), one.name()));
        }
        return names;
    }

    public List<UUID> find(String text) {
        if (searched == null) {
            return List.of();
        }
        var digits = text.replaceAll("\\D", "");
        return jdbc.sql("SELECT r.id FROM " + records + " WHERE " + searched + " LIMIT " + MOST_FOUND)
                .param("text", "%" + text.strip().replaceAll("([\\\\%_])", "\\\\$1") + "%")
                .param("digits", digits.length() < 9 ? null : digits.substring(digits.length() - 9), java.sql.Types.VARCHAR)
                .query(UUID.class).list();
    }
}
