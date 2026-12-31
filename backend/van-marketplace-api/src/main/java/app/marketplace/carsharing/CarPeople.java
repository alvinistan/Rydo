package app.marketplace.carsharing;

import app.marketplace.users.Accounts;
import java.util.Collection;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Names of travellers. Car owners often have one only in their registration, not in their account. */
@Component
class CarPeople {

    private final JdbcClient jdbc;
    private final Accounts accounts;

    CarPeople(JdbcClient jdbc, Accounts accounts) {
        this.jdbc = jdbc;
        this.accounts = accounts;
    }

    /** People without any name are not in the answer. */
    Map<UUID, String> names(Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        var names = new HashMap<UUID, String>();
        jdbc.sql("SELECT user_id, display_name FROM owners WHERE user_id IN (:ids)").param("ids", ids)
                .query(row -> { names.put(row.getObject("user_id", UUID.class), row.getString("display_name")); });
        names.putAll(accounts.givenNames(ids));
        return names;
    }
}
