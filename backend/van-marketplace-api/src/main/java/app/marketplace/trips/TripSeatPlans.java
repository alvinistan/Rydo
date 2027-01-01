package app.marketplace.trips;

import static app.marketplace.trips.TripRepository.time;

import app.marketplace.common.config.MarketplaceProperties;
import app.marketplace.common.error.ApiException;
import app.marketplace.inventory.Seats;
import app.marketplace.locations.Places;
import app.marketplace.owners.Owners;
import app.marketplace.trips.TripDto.AdminTrip;
import app.marketplace.trips.TripDto.AdminTripSeats;
import app.marketplace.trips.TripDto.SeatState;
import app.marketplace.trips.TripDto.SeatView;
import app.marketplace.trips.TripDto.SeatsChange;
import app.marketplace.trips.TripDto.SeatsView;
import app.marketplace.trips.TripDto.VehicleView;
import app.marketplace.trips.TripRepository.Trip;
import app.marketplace.vehicles.TripVehicles;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The seats of trips seen from above, for passengers, companies and admins. */
@Service
@Transactional(readOnly = true)
class TripSeatPlans {

    private static final int MOST = 500;

    private final JdbcClient jdbc;
    private final TripRepository trips;
    private final TripVehicles vehicles;
    private final Seats seats;
    private final Owners owners;
    private final Places places;
    private final ZoneId zone;

    TripSeatPlans(
            JdbcClient jdbc, TripRepository trips, TripVehicles vehicles, Seats seats, Owners owners, Places places, MarketplaceProperties properties) {
        this.jdbc = jdbc;
        this.trips = trips;
        this.vehicles = vehicles;
        this.seats = seats;
        this.owners = owners;
        this.places = places;
        this.zone = properties.timeZone();
    }

    /** Where each seat is and whether it is free. Before the trip is on sale, and after it was taken off, as planned. */
    List<SeatView> map(Trip trip) {
        var plan = vehicles.seats(trip.layoutId());
        var byLabel = plan.stream().collect(Collectors.toMap(TripVehicles.Seat::label, seat -> seat));
        var now = seats.ofTrip(trip.id());
        if (now.isEmpty()) {
            var closed = trip.closedSeats();
            return IntStream.range(0, plan.size()).mapToObj(i -> {
                var seat = plan.get(i);
                return new SeatView(
                        i + 1, seat.label(), seat.row(), seat.column(), seat.ladies(), closed.contains(seat.label()) ? SeatState.BLOCKED : SeatState.AVAILABLE);
            }).toList();
        }
        return now.stream().map(seat -> {
            var place = byLabel.get(seat.label());
            return new SeatView(seat.seatNo(), seat.label(), place.row(), place.column(), seat.ladies(), SeatState.valueOf(seat.state()));
        }).toList();
    }

    SeatsView view(Trip trip) {
        var map = map(trip);
        int blocked = count(map, SeatState.BLOCKED);
        return new SeatsView(
                map.size(), map.size() - blocked, blocked, count(map, SeatState.BOOKED), count(map, SeatState.HELD), count(map, SeatState.AVAILABLE),
                trip.ownSeats(), trip.canChangeSeats(), map);
    }

    private static int count(List<SeatView> map, SeatState state) {
        return (int) map.stream().filter(seat -> seat.state() == state).count();
    }

    // ---- the admin

    /** Trips of all companies that leave on this day. */
    List<AdminTrip> on(LocalDate day) {
        return admin(jdbc.sql(TripRepository.SELECT + "WHERE t.departs_at >= ? AND t.departs_at < ? ORDER BY t.departs_at, t.reference LIMIT " + MOST)
                .params(time(day.atStartOfDay(zone).toInstant()), time(day.plusDays(1).atStartOfDay(zone).toInstant())).query(Trip.class).list());
    }

    AdminTripSeats detail(UUID id) {
        var trip = trips.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "TRIP_NOT_FOUND", "There is no such trip."));
        return new AdminTripSeats(admin(List.of(trip)).getFirst(), view(trip), jdbc.sql("""
                SELECT c.created_at, coalesce(u.full_name, u.email) AS name, c.on_sale, array_to_string(c.closed_before, ',') AS before,
                       array_to_string(c.closed_after, ',') AS after
                FROM trip_seat_changes c JOIN users u ON u.id = c.changed_by WHERE c.trip_id = ? ORDER BY c.id DESC LIMIT 100
                """).param(id).query((row, n) -> new SeatsChange(
                        row.getObject("created_at", OffsetDateTime.class).toInstant(), row.getString("name"), row.getBoolean("on_sale"),
                        labels(row.getString("before")), labels(row.getString("after")))).list());
    }

    private static List<String> labels(String text) {
        return text == null ? null : text.isEmpty() ? List.of() : List.of(text.split(","));
    }

    private List<AdminTrip> admin(List<Trip> list) {
        var counts = seats.counts(list.stream().map(Trip::id).toList());
        var companies = owners.names(list.stream().map(Trip::ownerId).collect(Collectors.toSet()));
        var vans = vehicles.byId(list.stream().map(Trip::vehicleId).collect(Collectors.toSet()));
        var names = places.byId(list.stream().flatMap(t -> Stream.of(t.originId(), t.destinationId())).collect(Collectors.toSet()));
        return list.stream().map(t -> {
            var van = vans.get(t.vehicleId());
            var count = counts.get(t.id());
            int open = count == null ? t.openSeats() : count.total();
            return new AdminTrip(
                    t.id(), t.reference(), t.product(), t.status(), companies.get(t.ownerId()), new VehicleView(van.id(), van.registrationNumber(), van.title()),
                    names.get(t.originId()).name(), names.get(t.destinationId()).name(), t.departsAt(), t.passengerSeats(), open, t.passengerSeats() - open,
                    count == null ? 0 : count.booked(), count == null ? 0 : count.held(), count == null ? open : count.free(), t.ownSeats());
        }).toList();
    }
}
