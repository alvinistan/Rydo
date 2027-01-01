package app.marketplace.carsharing;

import app.marketplace.carsharing.CarOfferMoved.Move;
import app.marketplace.carsharing.CarPriceOfferDto.Acceptance;
import app.marketplace.carsharing.CarPriceOfferDto.Action;
import app.marketplace.carsharing.CarPriceOfferDto.Counter;
import app.marketplace.carsharing.CarPriceOfferDto.NewOffer;
import app.marketplace.carsharing.CarPriceOfferDto.Status;
import app.marketplace.carsharing.CarPriceOfferDto.Step;
import app.marketplace.carsharing.CarPriceOfferDto.View;
import app.marketplace.carsharing.CarTripRepository.Trip;
import app.marketplace.carsharing.domain.Negotiation;
import app.marketplace.carsharing.domain.Negotiation.Side;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.drivers.Drivers;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.users.Accounts;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Price offers for seats in shared cars. The two sides take turns until one accepts or refuses. An offer holds no seats: an
 * accepted one only gives this passenger the agreed price for a while. Each move is a new row in cs_offer_steps, and the
 * database changes the offer from it. Every move locks the trip first, like bookings do.
 */
@Service
@Transactional
class CarPriceOffers {

    /** Every offer sends a text message to the owner, so nobody can go on for ever. */
    private static final int MOST_FOR_A_TRIP = 3;
    private static final int MOST_OPEN = 10;

    private record Row(
            UUID id, UUID tripId, UUID passengerId, int seatCount, Status status, BigDecimal seatPrice, int counterOffers, Instant validUntil, UUID bookingId) {

        /** Nobody has to wait for the clean-up to see that the time has run out. */
        Status shown() {
            return isOpen() && bookingId == null && !validUntil.isAfter(Instant.now()) ? Status.EXPIRED : status;
        }

        boolean isOpen() {
            return status == Status.SENT || status == Status.COUNTERED || status == Status.ACCEPTED;
        }

        Negotiation negotiation() {
            return new Negotiation(Negotiation.Status.valueOf(shown().name()), seatPrice, counterOffers, validUntil);
        }
    }

    private record StepRow(UUID offerId, Action action, UUID actorId, BigDecimal seatPrice, String message, Instant createdAt) {}

    private static final String SELECT = """
            SELECT o.id, o.trip_id, o.passenger_id, o.seat_count, o.status, o.seat_price, o.counter_offers, o.valid_until,
                   (SELECT b.id FROM cs_bookings b WHERE b.offer_id = o.id AND cs_keeps_seats(b)) AS booking_id
            FROM cs_offers o\s""";

    private final JdbcClient jdbc;
    private final CarTripRepository trips;
    private final CarTripSearch search;
    private final CarTripWriter writer;
    private final CarOfferTerms terms;
    private final Owners owners;
    private final Drivers drivers;
    private final TripVehicles vehicles;
    private final Places places;
    private final Accounts accounts;
    private final CarReviews reviews;
    private final ApplicationEventPublisher events;
    private final TransactionTemplate transaction;

    CarPriceOffers(
            JdbcClient jdbc, CarTripRepository trips, CarTripSearch search, CarTripWriter writer, CarOfferTerms terms, Owners owners, Drivers drivers,
            TripVehicles vehicles, Places places, Accounts accounts, CarReviews reviews, ApplicationEventPublisher events, PlatformTransactionManager transactions) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.search = search;
        this.writer = writer;
        this.terms = terms;
        this.owners = owners;
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.places = places;
        this.accounts = accounts;
        this.reviews = reviews;
        this.events = events;
        this.transaction = new TransactionTemplate(transactions);
    }

    // ---- reading

    /** What waits for an answer or a booking comes first. */
    @Transactional(readOnly = true)
    List<View> list(Side side) {
        var order = " ORDER BY o.status IN ('SENT','COUNTERED','ACCEPTED') AND o.valid_until > now() DESC, o.created_at DESC LIMIT 200";
        if (side == Side.PASSENGER) {
            return views(jdbc.sql(SELECT + "WHERE o.passenger_id = ?" + order).param(CurrentUser.id()).query(Row.class).list(), side);
        }
        return owners.ofUser(CurrentUser.id()).map(owner -> views(jdbc.sql(SELECT + "JOIN cs_trips t ON t.id = o.trip_id WHERE t.owner_id = ?" + order)
                .param(owner.id()).query(Row.class).list(), side)).orElse(List.of());
    }

    @Transactional(readOnly = true)
    View get(UUID id, Side side) {
        return views(List.of(own(id, side)), side).getFirst();
    }

    // ---- the moves

    View offer(UUID tripId, NewOffer in) {
        var user = CurrentUser.id();
        // One request of a person after the other, so that the limits hold for requests at the same moment.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(user).query(Integer.class).single();
        trips.requireNotBarred(user);
        var trip = trips.lock(tripId).orElseThrow(CarPriceOffers::notOnSale);
        search.detail(tripId);
        if (Stream.of(ownerUser(trip), drivers.find(trip.driverId()).orElseThrow().userId()).anyMatch(user::equals)) {
            throw conflict("OWN_TRIP", "You cannot make an offer for your own car.");
        }
        var earlier = jdbc.sql(SELECT + "WHERE o.trip_id = ? AND o.passenger_id = ?").params(tripId, user).query(Row.class).list();
        for (var row : earlier) {
            if (row.isOpen() && row.shown() != Status.EXPIRED) {
                throw conflict("OFFER_EXISTS", "You already have an offer for this trip.");
            }
        }
        if (earlier.size() >= MOST_FOR_A_TRIP || open(user) >= MOST_OPEN) {
            throw conflict("TOO_MANY_OFFERS", "You have made too many offers. You can still pay the asked price.");
        }
        if (in.seats() > trip.freeSeats()) {
            throw conflict("NOT_ENOUGH_SEATS", "This trip does not have so many free seats any more.");
        }
        Negotiation.open(in.seatPrice(), terms.of(trip.ownerId()).on(trip), Instant.now());
        earlier.stream().filter(Row::isOpen).forEach(this::expire);
        var id = jdbc.sql("INSERT INTO cs_offers (trip_id, passenger_id, seat_count) VALUES (?, ?, ?) RETURNING id").params(tripId, user, in.seats())
                .query(UUID.class).single();
        step(id, Action.OFFER, user, in.seatPrice(), in.message());
        tell(id, trip, Move.OFFER, Side.PASSENGER);
        return get(id, Side.PASSENGER);
    }

    View counter(UUID id, Side side, Counter in) {
        return move(id, side, (row, trip) -> {
            stillPossible(row, trip);
            row.negotiation().counter(side, in.seatPrice(), terms.of(trip.ownerId()).on(trip), Instant.now());
            step(id, Action.COUNTER, CurrentUser.id(), in.seatPrice(), in.message());
            return Move.COUNTER;
        });
    }

    View accept(UUID id, Side side, Acceptance in) {
        return move(id, side, (row, trip) -> {
            stillPossible(row, trip);
            row.negotiation().accept(side, terms.of(trip.ownerId()).on(trip), Instant.now());
            if (in.seatPrice().compareTo(row.seatPrice()) != 0) {
                throw conflict("PRICE_CHANGED", "The offer has changed. Load it again.");
            }
            step(id, Action.ACCEPT, CurrentUser.id(), null, null);
            return Move.ACCEPT;
        });
    }

    View refuse(UUID id, Side side) {
        return move(id, side, (row, trip) -> {
            row.negotiation().refuse(side, Instant.now());
            step(id, Action.REFUSE, CurrentUser.id(), null, null);
            return Move.REFUSE;
        });
    }

    /** The passenger does not want the seats any more, until they are booked at the agreed price. */
    View withdraw(UUID id) {
        return move(id, Side.PASSENGER, (row, trip) -> {
            row.negotiation().withdraw();
            if (isBooked(id)) {
                throw conflict("OFFER_BOOKED", "You have already booked at this price.");
            }
            step(id, Action.WITHDRAW, CurrentUser.id(), null, null);
            return null;
        });
    }

    /** The trip is off. The caller has locked and cancelled it, and has ended the bookings that were not paid. */
    @Transactional(propagation = Propagation.MANDATORY)
    void endAll(UUID tripId) {
        jdbc.sql(SELECT + "WHERE o.trip_id = ? AND o.status IN ('SENT','COUNTERED','ACCEPTED')").param(tripId).query(Row.class).list().stream()
                .filter(row -> !isBooked(row.id())).forEach(this::expire);
    }

    /** Closes offers that nobody answered or booked in time, and those of trips that are no longer on sale. */
    @Scheduled(fixedDelay = 60_000, initialDelay = 105_000)
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void expire() {
        var over = SELECT + """
                JOIN cs_trips t ON t.id = o.trip_id WHERE o.status IN ('SENT','COUNTERED','ACCEPTED') AND (o.valid_until <= now() OR t.status <> 'PUBLISHED')
                  AND NOT EXISTS (SELECT 1 FROM cs_bookings b WHERE b.offer_id = o.id AND b.status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW'))\s""";
        for (var row : jdbc.sql(over + "LIMIT 500").query(Row.class).list()) {
            transaction.executeWithoutResult(state -> {
                trips.lock(row.tripId());
                jdbc.sql(over + "AND o.id = ?").param(row.id()).query(Row.class).optional().ifPresent(this::expire);
            });
        }
    }

    // ---- helpers

    private interface Change {
        Move apply(Row row, Trip trip);
    }

    private View move(UUID id, Side side, Change change) {
        if (side == Side.OWNER) {
            owners.currentForChange();
        }
        var trip = trips.lock(own(id, side).tripId()).orElseThrow();
        var made = change.apply(own(id, side), trip);
        if (made != null) {
            tell(id, trip, made, side);
        }
        return get(id, side);
    }

    /** On sale, and none of the two has blocked the other since. */
    private void stillPossible(Row row, Trip trip) {
        search.detail(trip.id());
        if (!trips.mayTravel(trip.id(), row.passengerId())) {
            throw notOnSale();
        }
    }

    private void step(UUID id, Action action, UUID actor, BigDecimal price, String message) {
        jdbc.sql("""
                INSERT INTO cs_offer_steps (offer_id, step_no, action, actor_id, seat_price, message)
                SELECT :id, count(*) + 1, :action, :actor::uuid, :price::numeric, :message FROM cs_offer_steps WHERE offer_id = :id
                """).param("id", id).param("action", action.name()).param("actor", actor).param("price", price)
                .param("message", message == null || message.isBlank() ? null : message.strip()).update();
    }

    private void expire(Row row) {
        step(row.id(), Action.EXPIRE, null, null, null);
    }

    private void tell(UUID id, Trip trip, Move move, Side by) {
        var row = find(id);
        var names = places.byId(List.of(trip.originId(), trip.destinationId()));
        var toOwner = by == Side.PASSENGER;
        events.publishEvent(new CarOfferMoved(
                move, toOwner ? ownerUser(trip) : row.passengerId(), toOwner, names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                trip.departsAt(), row.seatCount(), row.seatPrice(), row.validUntil()));
    }

    private UUID ownerUser(Trip trip) {
        return owners.find(trip.ownerId()).orElseThrow().userId();
    }

    private int open(UUID user) {
        return jdbc.sql("SELECT count(*) FROM cs_offers WHERE passenger_id = ? AND status IN ('SENT','COUNTERED') AND valid_until > now()").param(user)
                .query(Integer.class).single();
    }

    private boolean isBooked(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM cs_bookings WHERE offer_id = ? AND status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW'))")
                .param(id).query(Boolean.class).single();
    }

    private Row find(UUID id) {
        return jdbc.sql(SELECT + "WHERE o.id = ?").param(id).query(Row.class).optional().orElseThrow(CarPriceOffers::notFound);
    }

    /** An offer of other people looks the same as one that does not exist. */
    private Row own(UUID id, Side side) {
        var row = find(id);
        var mine = side == Side.PASSENGER
                ? row.passengerId().equals(CurrentUser.id())
                : ownerUser(trips.find(row.tripId()).orElseThrow()).equals(CurrentUser.id());
        if (!mine) {
            throw notFound();
        }
        return row;
    }

    private List<View> views(List<Row> rows, Side side) {
        if (rows.isEmpty()) {
            return List.of();
        }
        var steps = jdbc.sql("""
                SELECT offer_id, action, actor_id, seat_price, message, created_at FROM cs_offer_steps WHERE offer_id IN (:ids) ORDER BY offer_id, step_no
                """).param("ids", rows.stream().map(Row::id).toList()).query(StepRow.class).list().stream().collect(Collectors.groupingBy(StepRow::offerId));
        var found = trips.byId(rows.stream().map(Row::tripId).collect(Collectors.toSet()));
        var cars = vehicles.byId(found.values().stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var hosts = drivers.byId(found.values().stream().map(Trip::driverId).collect(Collectors.toSet()));
        var names = places.byId(found.values().stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        var people = side == Side.OWNER ? accounts.givenNames(rows.stream().map(Row::passengerId).collect(Collectors.toSet())) : null;
        var ratings = people == null ? Map.<UUID, CarReviewDto.Rating>of()
                : reviews.ratings(CarReviewDto.About.PASSENGER, rows.stream().map(Row::passengerId).collect(Collectors.toSet()));
        var settings = found.values().stream().map(Trip::ownerId).distinct().collect(Collectors.toMap(id -> id, terms::of));
        return rows.stream().map(row -> {
            var trip = found.get(row.tripId());
            var status = row.shown();
            var limits = settings.get(trip.ownerId());
            var lowest = limits.on(trip).lowestOffer();
            var mayCounter = (status == Status.SENT || status == Status.COUNTERED) && lowest != null && row.counterOffers() < limits.maxCounterOffers();
            var open = status == Status.SENT || status == Status.COUNTERED || status == Status.ACCEPTED;
            return new View(
                    row.id(), status, trip.id(), cars.get(trip.vehicleId()).title(), CarTripSearch.shortName(hosts.get(trip.driverId()).fullName()),
                    people == null ? "" : people.getOrDefault(row.passengerId(), ""), names.get(trip.originId()).name(), names.get(trip.destinationId()).name(),
                    trip.departsAt(), row.seatCount(), trip.seatPrice(), row.seatPrice(), row.seatPrice().multiply(BigDecimal.valueOf(row.seatCount())),
                    open ? row.validUntil() : null, mayCounter, mayCounter ? lowest : null, side == Side.OWNER ? writer.commission(trip.ownerId()) : null,
                    ratings.get(row.passengerId()), row.bookingId(), steps.get(row.id()).stream().map(s -> new Step(
                            s.action(), row.passengerId().equals(s.actorId()), s.seatPrice(), s.message(), s.createdAt())).toList());
        }).toList();
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "OFFER_NOT_FOUND", "There is no such offer.");
    }

    private static ApiException notOnSale() {
        return new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_ON_SALE", "This trip cannot be booked any more.");
    }
}
