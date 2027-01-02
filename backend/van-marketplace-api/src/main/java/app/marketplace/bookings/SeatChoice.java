package app.marketplace.bookings;

import app.marketplace.common.error.ApiException;
import app.marketplace.inventory.Seats;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.springframework.http.HttpStatus;

/** Finds seats on another trip for the people of a booking. */
final class SeatChoice {

    private SeatChoice() {}

    static List<Seats.Seat> free(List<Seats.Seat> seats) {
        return new ArrayList<>(seats.stream().filter(seat -> seat.state().equals("AVAILABLE")).toList());
    }

    /** Takes one free seat for each person. Women get the seats that are kept for them first, and nobody else gets those. */
    static Optional<List<Seats.Seat>> tryChoose(List<Boolean> women, List<Seats.Seat> free) {
        var chosen = new ArrayList<Seats.Seat>();
        for (boolean woman : women) {
            var seat = (woman ? free.stream().filter(Seats.Seat::ladies).findFirst() : Optional.<Seats.Seat>empty())
                    .or(() -> free.stream().filter(other -> !other.ladies()).findFirst());
            if (seat.isEmpty()) {
                return Optional.empty();
            }
            free.remove(seat.get());
            chosen.add(seat.get());
        }
        return Optional.of(chosen);
    }

    static List<Seats.Seat> choose(List<Boolean> women, List<Seats.Seat> free) {
        return tryChoose(women, free).orElseThrow(
                () -> new ApiException(HttpStatus.CONFLICT, "NOT_ENOUGH_SEATS", "The other trip does not have enough free seats any more."));
    }
}
