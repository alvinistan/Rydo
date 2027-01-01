package app.marketplace.privatehire;

import app.marketplace.bookings.BookingCancelled;
import app.marketplace.bookings.BookingConfirmed;
import app.marketplace.bookings.BookingEnded;
import app.marketplace.bookings.Bookings;
import app.marketplace.common.audit.StatusHistory;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import app.marketplace.owners.CompanyRatings;
import app.marketplace.owners.Owners;
import app.marketplace.owners.Owners.Owner;
import app.marketplace.privatehire.HireDto.AcceptInput;
import app.marketplace.privatehire.HireDto.DriverChoice;
import app.marketplace.privatehire.HireDto.QuoteInput;
import app.marketplace.privatehire.HireDto.QuoteStatus;
import app.marketplace.privatehire.HireDto.QuoteView;
import app.marketplace.privatehire.HireDto.RequestInput;
import app.marketplace.privatehire.HireDto.RequestStatus;
import app.marketplace.privatehire.HireDto.RequestView;
import app.marketplace.privatehire.HireDto.SeatTripView;
import app.marketplace.privatehire.HireDto.VanChoice;
import app.marketplace.routes.Routes;
import app.marketplace.trips.HireTrips;
import app.marketplace.vehiclecatalog.Catalogue;
import app.marketplace.vehicles.TripVehicles;
import java.math.BigDecimal;
import java.sql.Types;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * From asking for a van to the accepted price. Accepting reserves the van and makes a booking, which is then paid like
 * every other one. The booking tells when the money has come or when it did not.
 */
@Service
@Transactional
class Hires {

    private static final int MOST_OPEN = 5;
    private static final Duration SOONEST = Duration.ofHours(3);
    private static final Duration FURTHEST = Duration.ofDays(180);

    /** Reasons why a company cannot keep its price any more. The passenger need not know which one it is. */
    private static final Set<String> NOT_POSSIBLE_NOW =
            Set.of("VEHICLE_BUSY", "DRIVER_BUSY", "DRIVER_CANNOT_DRIVE", "VEHICLE_CANNOT_TRAVEL", "COMPANY_NOT_VERIFIED", "TOO_MANY_PASSENGERS");

    private record Request(
            UUID id, UUID passengerId, UUID originId, UUID destinationId, Instant departsAt, Instant arrivesAt, int passengerCount, int largeBags,
            UUID categoryId, boolean airConditioned, String note, RequestStatus status, Instant answersUntil, Instant pricesUntil) {}

    private record Quote(
            UUID id, UUID requestId, UUID ownerId, UUID vehicleId, UUID driverId, BigDecimal totalAmount, boolean fuelIncluded, boolean tollsIncluded,
            boolean parkingIncluded, int waitingHoursIncluded, BigDecimal extraHourPrice, QuoteStatus status, UUID tripId) {}

    private static final String REQUEST = """
            SELECT r.id, r.passenger_id, r.origin_id, r.destination_id, r.departs_at, r.arrives_at, r.passenger_count, r.large_bags, r.category_id,
                   r.air_conditioned, r.note, r.status, r.answers_until, r.prices_until
            FROM private_hire_requests r\s""";
    private static final String QUOTE = """
            SELECT q.id, q.request_id, q.owner_id, q.vehicle_id, q.driver_id, q.total_amount, q.fuel_included, q.tolls_included, q.parking_included,
                   q.waiting_hours_included, q.extra_hour_price, q.status, q.trip_id
            FROM fare_quotes q\s""";

    private final JdbcClient jdbc;
    private final HireTrips trips;
    private final Bookings bookings;
    private final Owners owners;
    private final CompanyRatings ratings;
    private final TripVehicles vehicles;
    private final Catalogue catalogue;
    private final Places places;
    private final Routes routes;
    private final StatusHistory history;
    private final ApplicationEventPublisher events;
    private final Duration answerTime;
    private final Duration decisionTime;

    Hires(
            JdbcClient jdbc, HireTrips trips, Bookings bookings, Owners owners, CompanyRatings ratings, TripVehicles vehicles, Catalogue catalogue, Places places, Routes routes,
            StatusHistory history, ApplicationEventPublisher events, @Value("${marketplace.hire.answer-hours}") int answerHours, @Value("${marketplace.hire.decision-hours}") int decisionHours) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.bookings = bookings;
        this.owners = owners;
        this.ratings = ratings;
        this.vehicles = vehicles;
        this.catalogue = catalogue;
        this.places = places;
        this.routes = routes;
        this.history = history;
        this.events = events;
        this.answerTime = Duration.ofHours(answerHours);
        this.decisionTime = Duration.ofHours(decisionHours);
    }

    // ---- the passenger

    RequestView ask(RequestInput in) {
        var user = CurrentUser.id();
        var now = Instant.now();
        if (in.departsAt().isBefore(now.plus(SOONEST)) || in.departsAt().isAfter(now.plus(FURTHEST))) {
            throw invalid("TIMES_WRONG", "Ask at least 3 hours and at most 180 days before the departure.");
        }
        places.usable(in.fromId());
        places.usable(in.toId());
        if (in.categoryId() != null && !catalogue.hasCategory(in.categoryId())) {
            throw invalid("CATEGORY_UNKNOWN", "Choose a vehicle size from the list.");
        }
        // One after the other, so that the limit holds.
        jdbc.sql("SELECT 1 FROM users WHERE id = ? FOR NO KEY UPDATE").param(user).query(Integer.class).single();
        if (jdbc.sql("SELECT count(*) FROM private_hire_requests WHERE passenger_id = ? AND status = 'OPEN' AND prices_until > now()").param(user)
                .query(Integer.class).single() >= MOST_OPEN) {
            throw conflict("TOO_MANY_REQUESTS_OPEN", "Stop one of your open requests first.");
        }
        var route = routes.between(in.fromId(), in.toId());
        var answers = earlier(now.plus(answerTime), in.departsAt().minus(Duration.ofHours(2)));
        var prices = earlier(answers.plus(decisionTime), in.departsAt().minus(Duration.ofHours(1)));
        var id = jdbc.sql("""
                INSERT INTO private_hire_requests (passenger_id, origin_id, destination_id, departs_at, arrives_at, passenger_count, large_bags, category_id,
                  air_conditioned, note, answers_until, prices_until)
                VALUES (:user, :from, :to, :departs, :arrives, :passengers, :bags, :category, :ac, :note, :answers, :prices) RETURNING id
                """).param("user", user).param("from", in.fromId()).param("to", in.toId()).param("departs", time(in.departsAt()))
                .param("arrives", time(in.departsAt().plusSeconds(route.durationS()))).param("passengers", in.passengers()).param("bags", in.largeBags())
                .param("category", in.categoryId(), Types.OTHER).param("ac", in.airConditioned())
                .param("note", in.note() == null || in.note().isBlank() ? null : in.note().strip()).param("answers", time(answers))
                .param("prices", time(prices)).query(UUID.class).single();
        history.record(StatusHistory.Kind.PRIVATE_HIRE, id, null, RequestStatus.OPEN.name(), user, null);
        var asked = get(id);
        events.publishEvent(new HireAsked(
                id, owners.usersSellingVanTrips(vehicles.ownersWith(in.passengers(), in.airConditioned())).stream().filter(other -> !other.equals(user)).toList(),
                asked.from(), asked.to(), asked.departsAt(), asked.passengers(), asked.answersUntil()));
        return asked;
    }

    @Transactional(readOnly = true)
    List<RequestView> list() {
        return views(jdbc.sql(REQUEST + "WHERE r.passenger_id = ? ORDER BY r.created_at DESC LIMIT 100").param(CurrentUser.id()).query(Request.class).list(), null);
    }

    @Transactional(readOnly = true)
    RequestView get(UUID id) {
        return views(List.of(own(id, "")), null).getFirst();
    }

    RequestView cancel(UUID id) {
        var request = own(id, "FOR UPDATE");
        if (request.status() != RequestStatus.OPEN) {
            throw conflict("REQUEST_ENDED", "This request has already ended.");
        }
        if (quotes(List.of(id)).stream().anyMatch(quote -> quote.status() == QuoteStatus.ACCEPTED)) {
            throw conflict("REQUEST_BEING_PAID", "Pay or cancel your booking first.");
        }
        close(request, RequestStatus.CANCELLED, QuoteStatus.DECLINED, CurrentUser.id());
        return get(id);
    }

    /** @return the booking, which now has to be paid */
    UUID accept(UUID quoteId, AcceptInput in) {
        var request = own(quote(quoteId).requestId(), "FOR UPDATE");
        // Read again after waiting for the request.
        var quote = quote(quoteId);
        if (quote.status() == QuoteStatus.ACCEPTED) {
            return bookings.ownOnTrip(quote.tripId()).orElseThrow(Hires::notFound);
        }
        if (request.status() != RequestStatus.OPEN || quote.status() != QuoteStatus.OFFERED || !request.pricesUntil().isAfter(Instant.now())) {
            throw gone();
        }
        if (quotes(List.of(request.id())).stream().anyMatch(other -> other.status() == QuoteStatus.ACCEPTED)) {
            throw conflict("REQUEST_BEING_PAID", "Pay or cancel your booking first.");
        }
        try {
            var trip = trips.reserve(new HireTrips.Hire(
                    quote.ownerId(), quote.vehicleId(), quote.driverId(), request.originId(), request.destinationId(), request.departsAt(),
                    arrival(request, quote.waitingHoursIncluded()), quote.totalAmount(), request.note()));
            jdbc.sql("UPDATE fare_quotes SET status = 'ACCEPTED', trip_id = ? WHERE id = ?").params(trip, quoteId).update();
            return bookings.hire(trip, new Bookings.Group(request.passengerCount(), in.women(), in.men()), in.fullName(), in.phone());
        } catch (ApiException e) {
            throw NOT_POSSIBLE_NOW.contains(e.code()) ? gone() : e;
        }
    }

    // ---- the company

    @Transactional(readOnly = true)
    List<RequestView> leads() {
        var owner = owners.current();
        owner.mustSellVanTrips();
        var vans = vehicles.ofOwner(owner.id()).stream().filter(TripVehicles.TripVehicle::onSale).toList();
        var most = vans.stream().mapToInt(van -> seats(van.layoutId())).max().orElse(0);
        var mostCool = vans.stream().filter(TripVehicles.TripVehicle::airConditioned).mapToInt(van -> seats(van.layoutId())).max().orElse(0);
        return views(jdbc.sql(REQUEST + """
                WHERE r.departs_at > now() AND r.passenger_id <> :user AND (
                  EXISTS (SELECT 1 FROM fare_quotes q WHERE q.request_id = r.id AND q.owner_id = :owner)
                  OR r.status = 'OPEN' AND r.answers_until > now() AND r.passenger_count <= CASE WHEN r.air_conditioned THEN :cool::int ELSE :most::int END
                    AND NOT EXISTS (SELECT 1 FROM private_hire_dismissals d WHERE d.request_id = r.id AND d.owner_id = :owner))
                ORDER BY r.answers_until LIMIT 200
                """).param("user", owner.userId()).param("owner", owner.id()).param("cool", mostCool).param("most", most).query(Request.class).list(), owner.id());
    }

    @Transactional(readOnly = true)
    List<VanChoice> vans(UUID requestId) {
        var owner = owners.current();
        owner.mustSellVanTrips();
        var request = lead(requestId, owner, "");
        return fitting(owner, request, 0).stream().map(van -> new VanChoice(
                van.id(), van.registrationNumber(), van.title(), van.seats(), van.airConditioned(), van.commissionPercent(),
                van.drivers().stream().map(driver -> new DriverChoice(driver.id(), driver.fullName())).toList(),
                van.givesWay().stream().map(trip -> new SeatTripView(trip.from(), trip.to(), trip.departsAt())).toList())).toList();
    }

    void dismiss(UUID requestId) {
        var owner = owners.current();
        lead(requestId, owner, "");
        jdbc.sql("INSERT INTO private_hire_dismissals (request_id, owner_id) VALUES (?, ?) ON CONFLICT DO NOTHING").params(requestId, owner.id()).update();
    }

    RequestView quote(QuoteInput in) {
        var owner = owners.currentForChange();
        owner.mustSellVanTrips();
        var request = lead(in.requestId(), owner, "FOR UPDATE");
        if (request.status() != RequestStatus.OPEN || !request.answersUntil().isAfter(Instant.now())) {
            throw conflict("REQUEST_ENDED", "This request has already ended.");
        }
        if (quotes(List.of(request.id())).stream().anyMatch(quote -> quote.ownerId().equals(owner.id())
                && (quote.status() == QuoteStatus.OFFERED || quote.status() == QuoteStatus.ACCEPTED))) {
            throw conflict("ALREADY_ANSWERED", "Withdraw your earlier price first.");
        }
        var van = fitting(owner, request, in.waitingHoursIncluded()).stream().filter(choice -> choice.id().equals(in.vehicleId())).findFirst()
                .orElseThrow(() -> conflict("VEHICLE_BUSY", "This vehicle cannot make the journey at that time."));
        if (van.drivers().stream().noneMatch(driver -> driver.id().equals(in.driverId()))) {
            throw conflict("DRIVER_BUSY", "This driver cannot make the journey at that time.");
        }
        jdbc.sql("""
                INSERT INTO fare_quotes (request_id, owner_id, vehicle_id, driver_id, total_amount, fuel_included, tolls_included, parking_included,
                  waiting_hours_included, extra_hour_price) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """).param(1, request.id()).param(2, owner.id()).param(3, in.vehicleId()).param(4, in.driverId()).param(5, in.price())
                .param(6, in.fuelIncluded()).param(7, in.tollsIncluded()).param(8, in.parkingIncluded()).param(9, in.waitingHoursIncluded())
                .param(10, in.extraHourPrice(), Types.NUMERIC).update();
        var answered = views(List.of(request), owner.id()).getFirst();
        events.publishEvent(new HirePriced(
                request.id(), request.passengerId(), owner.displayName(), in.price(), answered.from(), answered.to(), answered.departsAt(), answered.pricesUntil()));
        return answered;
    }

    RequestView withdraw(UUID quoteId) {
        var owner = owners.current();
        var quote = Optional.of(quote(quoteId)).filter(found -> found.ownerId().equals(owner.id())).orElseThrow(Hires::notFound);
        var request = lead(quote.requestId(), owner, "FOR UPDATE");
        if (jdbc.sql("UPDATE fare_quotes SET status = 'WITHDRAWN' WHERE id = ? AND status = 'OFFERED'").param(quoteId).update() == 0) {
            throw conflict("QUOTE_TAKEN", "The passenger is paying this price, or it has already ended.");
        }
        return views(List.of(request), owner.id()).getFirst();
    }

    // ---- what the booking says

    @EventListener
    void on(BookingConfirmed event) {
        quoteOf(event.trip().id()).ifPresent(quote -> {
            var request = request(quote.requestId(), "FOR UPDATE").orElseThrow();
            trips.paid(quote.tripId());
            close(request, RequestStatus.ACCEPTED, QuoteStatus.DECLINED, null);
        });
    }

    @EventListener
    void on(BookingEnded event) {
        quoteOf(event.tripId()).ifPresent(quote -> {
            trips.givenUp(quote.tripId());
            jdbc.sql("""
                    UPDATE fare_quotes q SET trip_id = NULL, status = CASE WHEN r.prices_until > now() THEN 'OFFERED' ELSE 'EXPIRED' END
                    FROM private_hire_requests r WHERE r.id = q.request_id AND q.id = ?
                    """).param(quote.id()).update();
        });
    }

    @EventListener
    void on(BookingCancelled event) {
        quoteOf(event.trip().id()).ifPresent(quote -> {
            var request = request(quote.requestId(), "FOR UPDATE").orElseThrow();
            if (event.reason() != BookingCancelled.Reason.TRIP_CANCELLED) {
                trips.cancelled(quote.tripId());
            }
            close(request, RequestStatus.CANCELLED, QuoteStatus.DECLINED, null);
        });
    }

    @Scheduled(fixedDelay = 300_000, initialDelay = 90_000)
    public void expire() {
        jdbc.sql(REQUEST + """
                WHERE r.status = 'OPEN' AND r.prices_until <= now()
                  AND NOT EXISTS (SELECT 1 FROM fare_quotes q WHERE q.request_id = r.id AND q.status = 'ACCEPTED') LIMIT 500 FOR UPDATE SKIP LOCKED
                """).query(Request.class).list().forEach(request -> close(request, RequestStatus.EXPIRED, QuoteStatus.EXPIRED, null));
    }

    private void close(Request request, RequestStatus to, QuoteStatus others, UUID actor) {
        jdbc.sql("UPDATE private_hire_requests SET status = ? WHERE id = ?").params(to.name(), request.id()).update();
        jdbc.sql("UPDATE fare_quotes SET status = ? WHERE request_id = ? AND status = 'OFFERED'").params(others.name(), request.id()).update();
        history.record(StatusHistory.Kind.PRIVATE_HIRE, request.id(), request.status().name(), to.name(), actor, null);
    }

    // ---- reading

    private List<HireTrips.Van> fitting(Owner owner, Request request, int waitingHours) {
        return trips.vans(owner.id(), request.departsAt(), arrival(request, waitingHours)).stream()
                .filter(van -> van.seats() >= request.passengerCount() && (van.airConditioned() || !request.airConditioned())).toList();
    }

    private static Instant arrival(Request request, int waitingHours) {
        return request.arrivesAt().plus(Duration.ofHours(waitingHours));
    }

    private int seats(UUID layoutId) {
        return (int) vehicles.seats(layoutId).stream().filter(seat -> !seat.closed()).count();
    }

    private Optional<Request> request(UUID id, String lock) {
        return jdbc.sql(REQUEST + "WHERE r.id = ? " + lock).param(id).query(Request.class).optional();
    }

    private Request own(UUID id, String lock) {
        return request(id, lock).filter(request -> request.passengerId().equals(CurrentUser.id())).orElseThrow(Hires::notFound);
    }

    /** A request as companies may see it. An own request is not a lead. */
    private Request lead(UUID id, Owner owner, String lock) {
        return request(id, lock).filter(request -> !request.passengerId().equals(owner.userId())).orElseThrow(Hires::notFound);
    }

    private Quote quote(UUID id) {
        return jdbc.sql(QUOTE + "WHERE q.id = ?").param(id).query(Quote.class).optional().orElseThrow(Hires::notFound);
    }

    private Optional<Quote> quoteOf(UUID tripId) {
        return jdbc.sql(QUOTE + "WHERE q.trip_id = ?").param(tripId).query(Quote.class).optional();
    }

    private List<Quote> quotes(Collection<UUID> requests) {
        return requests.isEmpty() ? List.of() : jdbc.sql(QUOTE + "WHERE q.request_id IN (:ids) ORDER BY q.total_amount, q.id").param("ids", requests)
                .query(Quote.class).list();
    }

    /** @param company the company that reads, or null for the passenger */
    private List<RequestView> views(List<Request> requests, UUID company) {
        var all = quotes(requests.stream().map(Request::id).toList());
        var quotes = all.stream().filter(quote -> company == null ? quote.status() != QuoteStatus.WITHDRAWN : quote.ownerId().equals(company)).toList();
        var vans = vehicles.byId(quotes.stream().map(Quote::vehicleId).collect(Collectors.toSet()));
        var companies = owners.names(quotes.stream().map(Quote::ownerId).collect(Collectors.toSet()));
        var rated = ratings.of(companies.keySet());
        var names = places.byId(requests.stream().flatMap(r -> Stream.of(r.originId(), r.destinationId())).collect(Collectors.toSet()));
        Map<UUID, List<QuoteView>> shown = quotes.stream().collect(Collectors.groupingBy(Quote::requestId, Collectors.mapping(quote -> {
            var van = vans.get(quote.vehicleId());
            return new QuoteView(
                    quote.id(), quote.status(), companies.get(quote.ownerId()), van.title(), seats(van.layoutId()), van.airConditioned(), quote.totalAmount(),
                    quote.fuelIncluded(), quote.tollsIncluded(), quote.parkingIncluded(), quote.waitingHoursIncluded(), quote.extraHourPrice(), rated.get(quote.ownerId()),
                    company == null && quote.tripId() != null ? bookings.ownOnTrip(quote.tripId()).orElse(null) : null);
        }, Collectors.toList())));
        return requests.stream().map(r -> new RequestView(
                r.id(), r.status(), names.get(r.originId()).name(), names.get(r.destinationId()).name(), r.departsAt(), r.arrivesAt(),
                routes.kilometresBetween(r.originId(), r.destinationId()), r.passengerCount(), r.largeBags(), r.categoryId(), r.airConditioned(), r.note(),
                r.answersUntil(), r.pricesUntil(), shown.getOrDefault(r.id(), List.of()))).toList();
    }

    private static Instant earlier(Instant a, Instant b) {
        return a.isBefore(b) ? a : b;
    }

    private static OffsetDateTime time(Instant at) {
        return OffsetDateTime.ofInstant(at, ZoneOffset.UTC);
    }

    private static ApiException gone() {
        return conflict("QUOTE_GONE", "This price is no longer possible. Please choose another one.");
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "HIRE_NOT_FOUND", "There is no such request or price.");
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
