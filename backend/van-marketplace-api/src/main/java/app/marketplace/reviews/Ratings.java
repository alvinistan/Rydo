package app.marketplace.reviews;

import app.marketplace.owners.CompanyRatings;
import java.math.BigDecimal;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The average of a company, without hidden reviews. Apart from the reviews, because search needs it and the reviews need trips. */
@Service
@Transactional(readOnly = true)
class Ratings implements CompanyRatings {

    private record Average(UUID ownerId, BigDecimal average, int reviews) {}

    private final JdbcClient jdbc;

    Ratings(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public Map<UUID, Rating> of(Collection<UUID> ownerIds) {
        return ownerIds.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT owner_id, round(avg(rating), 1) AS average, count(*)::int AS reviews FROM reviews WHERE status = 'PUBLISHED' AND owner_id IN (:ids) GROUP BY owner_id
                """).param("ids", ownerIds).query(Average.class).list().stream()
                .collect(Collectors.toMap(Average::ownerId, one -> new Rating(one.average(), one.reviews())));
    }
}
