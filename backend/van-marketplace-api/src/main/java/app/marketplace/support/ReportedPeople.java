package app.marketplace.support;

import app.marketplace.carsharing.CarSafety;
import app.marketplace.carsharing.CarStanding;
import app.marketplace.common.error.ApiException;
import app.marketplace.support.HelpDto.ReportedPerson;
import app.marketplace.support.HelpDto.Side;
import app.marketplace.support.HelpDto.Topic;
import app.marketplace.users.Account;
import app.marketplace.users.Accounts;
import java.time.Instant;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Whom people of shared cars have reported, and what the team does about it. Nobody is told who wrote the report. */
@Service
@Transactional
class ReportedPeople {

    private static final int MOST_SHOWN = 200;

    private record Row(UUID person, boolean asOwner, int reports, int waiting, Instant lastAt, UUID lastReport, String topics) {}

    private final JdbcClient jdbc;
    private final Accounts accounts;
    private final CarSafety cars;
    private final CarStanding standing;

    ReportedPeople(JdbcClient jdbc, Accounts accounts, CarSafety cars, CarStanding standing) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.cars = cars;
        this.standing = standing;
    }

    /** Somebody who shares a car and also travels in others can be in the list twice. */
    @Transactional(readOnly = true)
    List<ReportedPerson> list() {
        var rows = jdbc.sql("""
                SELECT about_user_id AS person, side = 'PASSENGER' AS as_owner, count(*)::int AS reports, count(*) FILTER (WHERE status <> 'CLOSED')::int AS waiting,
                  max(created_at) AS last_at, (array_agg(id ORDER BY created_at DESC))[1] AS last_report, string_agg(DISTINCT topic, ',') AS topics
                FROM support_tickets WHERE about_user_id IS NOT NULL GROUP BY 1, 2
                ORDER BY count(*) FILTER (WHERE status <> 'CLOSED') = 0, count(*) DESC, max(created_at) DESC LIMIT ?
                """).param(MOST_SHOWN).query(Row.class).list();
        var ids = rows.stream().map(Row::person).collect(Collectors.toSet());
        var names = cars.names(ids);
        var standings = standing.of(ids);
        return rows.stream().map(row -> {
            var one = standings.get(row.person());
            return new ReportedPerson(
                    row.person(), row.asOwner() ? Side.CAR_OWNER : Side.PASSENGER, names.getOrDefault(row.person(), ""),
                    accounts.find(row.person()).map(Account::phone).orElse(null), row.reports(), row.waiting(), row.lastAt(), row.lastReport(),
                    Arrays.stream(row.topics().split(",")).map(Topic::valueOf).sorted().toList(), row.asOwner() ? one.ownerWarnings() : one.passengerWarnings(),
                    row.asOwner() ? one.carOwnerId() : null, row.asOwner() ? one.suspended() : one.barredReason() != null, row.asOwner() ? null : one.barredReason());
        }).toList();
    }

    void warn(UUID person, Side as, String text) {
        mustBeReported(person, as);
        standing.warn(person, as == Side.CAR_OWNER, text.strip());
    }

    /** Only passengers. Car owners are suspended in their registration, where their cars and trips are. */
    void block(UUID person, String reason) {
        mustBeReported(person, Side.PASSENGER);
        standing.bar(person, reason.strip());
    }

    void unblock(UUID person) {
        standing.allow(person);
    }

    private void mustBeReported(UUID person, Side as) {
        if (as == Side.DRIVER || !jdbc.sql("SELECT EXISTS (SELECT 1 FROM support_tickets WHERE about_user_id = ? AND (side = 'PASSENGER') = ?)")
                .params(person, as == Side.CAR_OWNER).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NOT_REPORTED", "Nobody has reported this person.");
        }
    }
}
