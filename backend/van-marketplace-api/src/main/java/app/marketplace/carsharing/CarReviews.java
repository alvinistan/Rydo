package app.marketplace.carsharing;

import app.marketplace.carsharing.CarReviewDto.About;
import app.marketplace.carsharing.CarReviewDto.AdminView;
import app.marketplace.carsharing.CarReviewDto.Input;
import app.marketplace.carsharing.CarReviewDto.Mine;
import app.marketplace.carsharing.CarReviewDto.OfBooking;
import app.marketplace.carsharing.CarReviewDto.Profile;
import app.marketplace.carsharing.CarReviewDto.Rating;
import app.marketplace.carsharing.CarReviewDto.Review;
import app.marketplace.carsharing.CarReviewDto.ToRate;
import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.releases.PassengerReleases;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The two people of a finished booking rate each other. Neither sees what the other wrote before both have written or the time is over. */
@Service
@Transactional
class CarReviews {

    private static final int MOST = 50;
    private static final int MOST_FOR_STAFF = 200;

    private record Booking(
            UUID tripId, UUID passengerId, UUID ownerUserId, UUID originId, UUID destinationId, Instant departsAt, String status, Instant until, boolean open) {}

    private record Row(UUID id, About about, UUID authorId, int rating, String comment, Instant createdAt) {}

    private static final String ROWS = "SELECT id, about, author_id, rating, comment, created_at FROM ";

    private final JdbcClient jdbc;
    private final Owners owners;
    private final CarPeople people;
    private final Places places;
    private final PassengerReleases releases;
    private final AuditRecorder audit;
    private final ApplicationEventPublisher events;

    CarReviews(JdbcClient jdbc, Owners owners, CarPeople people, Places places, PassengerReleases releases, AuditRecorder audit, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.owners = owners;
        this.people = people;
        this.places = places;
        this.releases = releases;
        this.audit = audit;
        this.events = events;
    }

    // ---- of one booking

    @Transactional(readOnly = true)
    OfBooking ofBooking(UUID bookingId) {
        return view(bookingId, find(bookingId, ""));
    }

    OfBooking write(UUID bookingId, Input in) {
        // Two people who write at the same moment take turns, so the second one is told that both can be seen.
        var booking = find(bookingId, " FOR UPDATE OF b");
        var me = CurrentUser.id();
        var toOwner = me.equals(booking.passengerId());
        if (!booking.open()) {
            throw new ApiException(HttpStatus.CONFLICT, "REVIEW_CLOSED", "This trip cannot be rated now.");
        }
        var saved = jdbc.sql("INSERT INTO cs_reviews (booking_id, about, author_id, rating, comment) VALUES (?, ?, ?, ?, ?) ON CONFLICT DO NOTHING")
                .params(bookingId, (toOwner ? About.OWNER : About.PASSENGER).name(), me, in.rating(), in.comment() == null || in.comment().isBlank() ? null : in.comment().strip())
                .update();
        if (saved == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "REVIEW_WRITTEN", "You have already rated this trip.");
        }
        var both = jdbc.sql("SELECT count(*) = 2 FROM cs_reviews WHERE booking_id = ?").param(bookingId).query(Boolean.class).single();
        var names = names(booking);
        events.publishEvent(new CarReviewed(
                other(booking), toOwner, names.get(booking.originId()).name(), names.get(booking.destinationId()).name(), both));
        return view(bookingId, booking);
    }

    private Booking find(UUID bookingId, String lock) {
        var me = CurrentUser.id();
        return jdbc.sql("""
                SELECT b.trip_id, b.passenger_id, o.user_id AS owner_user_id, t.origin_id, t.destination_id, t.departs_at, b.status, t.completed_at + cs_review_time() AS until,
                       coalesce(b.status = 'COMPLETED' AND t.completed_at + cs_review_time() > now(), false) AS open
                FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id WHERE b.id = ?""" + lock)
                .param(bookingId).query(Booking.class).optional()
                .filter(booking -> me.equals(booking.passengerId()) || me.equals(booking.ownerUserId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "BOOKING_NOT_FOUND", "There is no such booking."));
    }

    private OfBooking view(UUID bookingId, Booking booking) {
        var me = CurrentUser.id();
        var mine = jdbc.sql(ROWS + "cs_reviews WHERE booking_id = ? AND author_id = ?").params(bookingId, me).query(Row.class).optional();
        var theirs = jdbc.sql(ROWS + "cs_known_reviews WHERE booking_id = ? AND author_id <> ?").params(bookingId, me).query(Row.class).optional();
        var names = names(booking);
        // The owner may not see who travelled when nobody released it.
        var hidden = !me.equals(booking.passengerId()) && !releases.shown(PassengerReleases.Service.CAR_SHARING, booking.tripId());
        return new OfBooking(
                hidden ? "" : name(other(booking), !me.equals(booking.passengerId())), names.get(booking.originId()).name(), names.get(booking.destinationId()).name(),
                booking.departsAt(), booking.open() && mine.isEmpty() ? booking.until() : null, mine.map(this::review).orElse(null), theirs.map(row -> hidden ? review(row, "") : review(row)).orElse(null));
    }

    private static UUID other(Booking booking) {
        return CurrentUser.id().equals(booking.passengerId()) ? booking.ownerUserId() : booking.passengerId();
    }

    private Map<UUID, Places.Place> names(Booking booking) {
        return places.byId(List.of(booking.originId(), booking.destinationId()));
    }

    // ---- of one person

    /** What an owner has got, and the passengers that the owner can rate now. */
    @Transactional(readOnly = true)
    Mine ofOwner() {
        var owner = owners.current();
        var counts = jdbc.sql("SELECT rating::int AS rating, count(*)::int AS count FROM cs_known_reviews WHERE about = 'OWNER' AND subject_id = ? GROUP BY rating")
                .param(owner.userId()).query((row, n) -> Map.entry(row.getInt("rating"), row.getInt("count"))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
        record Open(UUID bookingId, UUID tripId, UUID passengerId, Instant departsAt, Instant until) {}
        var open = jdbc.sql("""
                SELECT b.id AS booking_id, b.trip_id, b.passenger_id, t.departs_at, t.completed_at + cs_review_time() AS until FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id
                WHERE t.owner_id = ? AND b.status = 'COMPLETED' AND t.completed_at + cs_review_time() > now()
                  AND NOT EXISTS (SELECT 1 FROM cs_reviews r WHERE r.booking_id = b.id AND r.about = 'PASSENGER') ORDER BY t.completed_at, b.id
                """).param(owner.id()).query(Open.class).list();
        var shown = releases.shown(PassengerReleases.Service.CAR_SHARING, open.stream().map(Open::tripId).collect(Collectors.toSet()));
        var names = people.names(open.stream().map(Open::passengerId).toList());
        return new Mine(
                ratings(About.OWNER, List.of(owner.userId())).get(owner.userId()), IntStream.rangeClosed(1, 5).mapToObj(stars -> counts.getOrDefault(stars, 0)).toList(),
                about(owner.userId()),
                open.stream().map(row -> new ToRate(row.bookingId(), shown.contains(row.tripId()) ? shortName(names.get(row.passengerId()), true) : "", row.departsAt(), row.until())).toList());
    }

    /** People without reviews are not in the answer. */
    @Transactional(readOnly = true)
    Map<UUID, Rating> ratings(About about, Collection<UUID> ids) {
        return ids.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT subject_id, round(avg(rating), 1) AS average, count(*)::int AS count FROM cs_known_reviews WHERE about = :about AND subject_id IN (:ids) GROUP BY subject_id
                """).param("about", about.name()).param("ids", ids)
                .query((row, n) -> Map.entry(row.getObject("subject_id", UUID.class), new Rating(row.getBigDecimal("average"), row.getInt("count")))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    /** By owner, not by account. */
    @Transactional(readOnly = true)
    Map<UUID, Rating> ofOwners(Collection<UUID> ownerIds) {
        if (ownerIds.isEmpty()) {
            return Map.of();
        }
        var users = jdbc.sql("SELECT id, user_id FROM owners WHERE id IN (:ids)").param("ids", ownerIds)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getObject("user_id", UUID.class))).list();
        var ratings = ratings(About.OWNER, users.stream().map(Map.Entry::getValue).toList());
        return users.stream().filter(user -> ratings.containsKey(user.getValue())).collect(Collectors.toMap(Map.Entry::getKey, user -> ratings.get(user.getValue())));
    }

    /** What a passenger sees of an owner before booking. */
    @Transactional(readOnly = true)
    Profile profile(UUID ownerId, String name, LocalDate since) {
        record Trips(int finished, int cancelled) {}
        var user = owners.find(ownerId).orElseThrow().userId();
        var trips = jdbc.sql("SELECT count(*) FILTER (WHERE status = 'COMPLETED')::int AS finished, count(*) FILTER (WHERE let_down)::int AS cancelled FROM cs_trips WHERE owner_id = ?")
                .param(ownerId).query(Trips.class).single();
        return new Profile(name, since, ratings(About.OWNER, List.of(user)).get(user), trips.finished(), trips.cancelled(), about(user));
    }

    /** Bookings that this passenger can still rate, and until when. */
    @Transactional(readOnly = true)
    Map<UUID, Instant> toRate(Collection<UUID> bookings) {
        record Open(UUID id, Instant until) {}
        return bookings.isEmpty() ? Map.of() : jdbc.sql("""
                SELECT b.id, t.completed_at + cs_review_time() AS until FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id
                WHERE b.id IN (:ids) AND b.status = 'COMPLETED' AND t.completed_at + cs_review_time() > now()
                  AND NOT EXISTS (SELECT 1 FROM cs_reviews r WHERE r.booking_id = b.id AND r.about = 'OWNER')
                """).param("ids", bookings).query(Open.class).list().stream().collect(Collectors.toMap(Open::id, Open::until));
    }

    private List<Review> about(UUID owner) {
        var rows = jdbc.sql(ROWS + "cs_known_reviews WHERE about = 'OWNER' AND subject_id = ? ORDER BY created_at DESC LIMIT ?").params(owner, MOST).query(Row.class).list();
        var names = people.names(rows.stream().map(Row::authorId).toList());
        return rows.stream().map(row -> review(row, shortName(names.get(row.authorId()), true))).toList();
    }

    private Review review(Row row) {
        return review(row, name(row.authorId(), row.about() == About.OWNER));
    }

    private static Review review(Row row, String name) {
        return new Review(row.id(), name, row.rating(), row.comment(), row.createdAt());
    }

    private String name(UUID person, boolean passenger) {
        return shortName(people.names(List.of(person)).get(person), passenger);
    }

    /** An owner is "K. Aravinthan" everywhere, and a passenger "Meena R." */
    private static String shortName(String fullName, boolean passenger) {
        if (fullName == null || fullName.isBlank()) {
            return "";
        }
        if (!passenger) {
            return CarTripSearch.shortName(fullName);
        }
        var words = fullName.strip().split("\\s+");
        return words.length == 1 ? words[0] : words[0] + " " + CarTripSearch.firstLetter(words[words.length - 1]) + ".";
    }

    // ---- for the team

    @Transactional(readOnly = true)
    List<AdminView> list(boolean low) {
        return admin("WHERE NOT :low OR r.rating <= 2", Map.of("low", low));
    }

    AdminView hide(UUID id, String reason) {
        return change(id, reason.strip(), "HIDE", "PUBLISHED", "HIDDEN");
    }

    AdminView show(UUID id) {
        return change(id, null, "SHOW", "HIDDEN", "PUBLISHED");
    }

    private AdminView change(UUID id, String reason, String action, String from, String to) {
        var changed = jdbc.sql("UPDATE cs_reviews SET hidden_reason = :reason WHERE id = :id AND (hidden_reason IS NULL) = :hide")
                .param("reason", reason, java.sql.Types.VARCHAR).param("id", id).param("hide", reason != null).update();
        var review = Optional.of(admin("WHERE r.id = :id", Map.of("id", id))).filter(found -> !found.isEmpty())
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "There is no such review.")).getFirst();
        if (changed == 1) {
            audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", action, "CAR_REVIEW", id, Map.of("status", from), AuditRecorder.decided(to, reason)));
        }
        return review;
    }

    private List<AdminView> admin(String where, Map<String, ?> values) {
        record Found(
                UUID id, String reference, About about, UUID ownerId, UUID authorId, UUID subjectId, int rating, String comment, Instant createdAt, boolean open,
                String hiddenReason) {}
        var rows = jdbc.sql("""
                SELECT r.id, b.reference, r.about, t.owner_id, r.author_id, CASE r.about WHEN 'OWNER' THEN o.user_id ELSE b.passenger_id END AS subject_id, r.rating,
                       r.comment, r.created_at, k.id IS NOT NULL AS open, r.hidden_reason
                FROM cs_reviews r JOIN cs_bookings b ON b.id = r.booking_id JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
                LEFT JOIN cs_known_reviews k ON k.id = r.id %s ORDER BY r.created_at DESC LIMIT %d
                """.formatted(where, MOST_FOR_STAFF)).params(values).query(Found.class).list();
        var names = people.names(rows.stream().flatMap(row -> Stream.of(row.authorId(), row.subjectId())).collect(Collectors.toSet()));
        return rows.stream().map(row -> new AdminView(
                row.id(), row.reference(), row.about(), row.ownerId(), names.getOrDefault(row.authorId(), ""), names.getOrDefault(row.subjectId(), ""), row.rating(),
                row.comment(), row.createdAt(), row.open(), row.hiddenReason())).toList();
    }
}
