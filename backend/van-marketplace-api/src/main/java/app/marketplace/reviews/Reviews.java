package app.marketplace.reviews;

import app.marketplace.bookings.Bookings;
import app.marketplace.bookings.Bookings.Travelled;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.owners.CompanyRatings;
import app.marketplace.owners.Owners;
import app.marketplace.reviews.ReviewDto.AdminView;
import app.marketplace.reviews.ReviewDto.CompanyView;
import app.marketplace.reviews.ReviewDto.Decision;
import app.marketplace.reviews.ReviewDto.Input;
import app.marketplace.reviews.ReviewDto.Mine;
import app.marketplace.reviews.ReviewDto.OfCompany;
import app.marketplace.reviews.ReviewDto.Own;
import app.marketplace.reviews.ReviewDto.Praise;
import app.marketplace.reviews.ReviewDto.VanRating;
import app.marketplace.reviews.ReviewDto.View;
import app.marketplace.trips.TripSales;
import app.marketplace.users.Accounts;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** One rating for each finished booking, about the company that made the trip. Nobody can change it, and only an admin can hide it. */
@Service
@Transactional(readOnly = true)
class Reviews {

    private static final Duration TIME_TO_RATE = Duration.ofDays(30);
    private static final int SHOWN = 50;
    private static final int LISTED = 200;
    private static final String SELECT = "SELECT id, booking_id, owner_id, rating, array_to_string(praise, ',') AS praise, comment, status, created_at FROM reviews ";

    private record Row(UUID id, UUID bookingId, UUID ownerId, int rating, String praise, String comment, String status, Instant createdAt) {

        List<Praise> praises() {
            return praise.isEmpty() ? List.of() : List.of(praise.split(",")).stream().map(Praise::valueOf).sorted().toList();
        }

        boolean hidden() {
            return status.equals("HIDDEN");
        }
    }

    private final JdbcClient jdbc;
    private final Bookings bookings;
    private final TripSales trips;
    private final Owners owners;
    private final CompanyRatings ratings;
    private final Accounts accounts;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    Reviews(JdbcClient jdbc, Bookings bookings, TripSales trips, Owners owners, CompanyRatings ratings, Accounts accounts, AuditRecorder audit,
            ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.bookings = bookings;
        this.trips = trips;
        this.owners = owners;
        this.ratings = ratings;
        this.accounts = accounts;
        this.audit = audit;
        this.events = events;
    }

    /** Only of a trip that people can see, so that nobody can ask for every company. */
    OfCompany ofTrip(UUID tripId) {
        var owner = trips.companyOnSale(tripId);
        var rows = jdbc.sql(SELECT + "WHERE owner_id = ? AND status = 'PUBLISHED' ORDER BY created_at DESC, id LIMIT ?").params(owner, SHOWN).query(Row.class).list();
        var authors = authors(rows);
        return new OfCompany(
                owners.names(List.of(owner)).get(owner), ratings.of(List.of(owner)).get(owner),
                rows.stream().map(row -> new View(authors.get(row.bookingId()), row.rating(), row.praises(), row.comment(), row.createdAt())).toList());
    }

    List<UUID> open() {
        var travelled = bookings.travelledSince(CurrentUser.id(), Instant.now().minus(TIME_TO_RATE));
        var rated = travelled.isEmpty() ? new HashSet<UUID>() : new HashSet<>(
                jdbc.sql("SELECT booking_id FROM reviews WHERE booking_id IN (:ids)").param("ids", travelled).query(UUID.class).list());
        return travelled.stream().filter(id -> !rated.contains(id)).toList();
    }

    Own own(UUID bookingId) {
        requireOwn(bookingId);
        return find("booking_id", bookingId).map(Reviews::view).orElseThrow(Reviews::notFound);
    }

    @Transactional
    Own write(UUID bookingId, Input in) {
        requireOwn(bookingId);
        var trip = bookings.travelled(List.of(bookingId)).get(bookingId);
        if (trip == null) {
            throw new ApiException(HttpStatus.CONFLICT, "TRIP_NOT_FINISHED", "Only a finished trip can be rated.");
        }
        if (trip.finishedAt().isBefore(Instant.now().minus(TIME_TO_RATE))) {
            throw new ApiException(HttpStatus.CONFLICT, "TOO_LATE_TO_REVIEW", "A trip can be rated for 30 days.");
        }
        var comment = in.comment() == null || in.comment().isBlank() ? null : in.comment().strip();
        var praise = in.praise().stream().map(Enum::name).sorted().collect(Collectors.joining(","));
        // Sent twice, it stays one review. The first one counts.
        var written = jdbc.sql("""
                INSERT INTO reviews (booking_id, owner_id, rating, praise, comment) VALUES (:booking, :owner, :rating, string_to_array(:praise, ','), :comment)
                ON CONFLICT (booking_id) DO NOTHING
                """).param("booking", bookingId).param("owner", trip.ownerId()).param("rating", in.rating()).param("praise", praise).param("comment", comment).update();
        if (written == 1) {
            events.publishEvent(new TripReviewed(trips.summaries(List.of(trip.tripId())).get(trip.tripId()), in.rating()));
        }
        return find("booking_id", bookingId).map(Reviews::view).orElseThrow();
    }

    // ---- the company

    /** Hidden reviews count nowhere. */
    Mine mine() {
        var owner = owners.current().id();
        var counts = jdbc.sql("""
                SELECT (SELECT count(*) FROM reviews WHERE owner_id = ? AND status = 'PUBLISHED' AND rating = stars)::int FROM generate_series(1, 5) AS stars ORDER BY stars
                """).param(owner).query(Integer.class).list();
        var vans = jdbc.sql("""
                SELECT v.registration_number, round(avg(r.rating), 1) AS average, count(*)::int AS reviews
                FROM reviews r JOIN bookings b ON b.id = r.booking_id JOIN trips t ON t.id = b.trip_id JOIN vehicles v ON v.id = t.vehicle_id
                WHERE r.owner_id = ? AND r.status = 'PUBLISHED' GROUP BY v.registration_number ORDER BY average DESC, reviews DESC, v.registration_number
                """).param(owner).query(VanRating.class).list();
        var rows = jdbc.sql(SELECT + "WHERE owner_id = ? AND status = 'PUBLISHED' ORDER BY created_at DESC, id LIMIT ?").params(owner, LISTED).query(Row.class).list();
        var travelled = bookings.travelled(rows.stream().map(Row::bookingId).toList());
        var summaries = trips.summaries(travelled.values().stream().map(Travelled::tripId).collect(Collectors.toSet()));
        var authors = authors(rows);
        return new Mine(ratings.of(List.of(owner)).get(owner), counts, vans, rows.stream().map(row -> {
            var trip = summaries.get(travelled.get(row.bookingId()).tripId());
            return new CompanyView(
                    row.id(), authors.get(row.bookingId()), row.rating(), row.praises(), row.comment(), trip.from(), trip.to(), trip.departsAt(),
                    trip.registrationNumber(), trip.driver());
        }).toList());
    }

    // ---- admins

    List<AdminView> list(boolean hidden) {
        return views(jdbc.sql(SELECT + "WHERE status = ? ORDER BY created_at DESC, id LIMIT ?").params(hidden ? "HIDDEN" : "PUBLISHED", LISTED).query(Row.class).list());
    }

    @Transactional
    AdminView decide(UUID id, Decision in) {
        var row = jdbc.sql(SELECT + "WHERE id = ? FOR UPDATE").param(id).query(Row.class).optional().orElseThrow(Reviews::notFound);
        owners.refuseOwnCheck(row.ownerId(), CurrentUser.id());
        if (row.hidden() != in.hidden()) {
            var to = in.hidden() ? "HIDDEN" : "PUBLISHED";
            jdbc.sql("UPDATE reviews SET status = ?, moderated_by = ? WHERE id = ?").params(to, CurrentUser.id(), id).update();
            audit.record(new AuditRecorder.Entry(
                    CurrentUser.id(), "ADMIN", in.hidden() ? "HIDE" : "SHOW", "REVIEW", id, Map.of("status", row.status()), Map.of("status", to, "reason", in.reason().strip())));
        }
        return views(List.of(find("id", id).orElseThrow())).getFirst();
    }

    private List<AdminView> views(List<Row> rows) {
        var travelled = bookings.travelled(rows.stream().map(Row::bookingId).toList());
        var summaries = trips.summaries(travelled.values().stream().map(Travelled::tripId).collect(Collectors.toSet()));
        var authors = authors(rows);
        return rows.stream().map(row -> {
            var booking = travelled.get(row.bookingId());
            var trip = summaries.get(booking.tripId());
            return new AdminView(
                    row.id(), booking.reference(), trip.company(), authors.get(row.bookingId()), row.rating(), row.praises(), row.comment(), trip.from(), trip.to(),
                    trip.departsAt(), row.hidden(), row.createdAt());
        }).toList();
    }

    // ---- reading

    /** The first name and one letter. Empty when the passenger has written no name. */
    private Map<UUID, String> authors(List<Row> rows) {
        var travelled = bookings.travelled(rows.stream().map(Row::bookingId).toList());
        var names = accounts.names(travelled.values().stream().map(Travelled::passengerId).collect(Collectors.toSet()));
        return travelled.values().stream().collect(Collectors.toMap(Travelled::bookingId, one -> shortName(names.get(one.passengerId()))));
    }

    static String shortName(String name) {
        if (name == null || name.isBlank()) {
            return "";
        }
        var parts = name.strip().split("\\s+");
        return parts.length == 1 ? parts[0] : parts[0] + " " + parts[parts.length - 1].substring(0, parts[parts.length - 1].offsetByCodePoints(0, 1)) + ".";
    }

    private Optional<Row> find(String column, UUID id) {
        return jdbc.sql(SELECT + "WHERE " + column + " = ?").param(id).query(Row.class).optional();
    }

    private static Own view(Row row) {
        return new Own(row.rating(), row.praises(), row.comment(), row.createdAt());
    }

    private void requireOwn(UUID bookingId) {
        if (!bookings.isOwn(bookingId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking.");
        }
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "REVIEW_NOT_FOUND", "There is no such review.");
    }
}
