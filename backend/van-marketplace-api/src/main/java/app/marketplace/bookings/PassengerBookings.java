package app.marketplace.bookings;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The van bookings of one passenger, for the team. */
@Service
@Transactional(readOnly = true)
public class PassengerBookings {

    /** @param held whether the ticket waits for another date */
    public record Line(
            String reference, Places.Name from, Places.Name to, Instant departsAt, Instant arrivesAt, int people, boolean wholeVan, BigDecimal fare, boolean cash, String status,
            boolean held, String replacedBy) {}

    private final Bookings bookings;

    PassengerBookings(Bookings bookings) {
        this.bookings = bookings;
    }

    /** The newest first. */
    public List<Line> of(UUID passenger) {
        return bookings.ofPassenger(passenger).stream().map(booking -> new Line(
                booking.reference(), booking.from(), booking.to(), booking.departsAt(), booking.arrivesAt(), booking.passengerCount(),
                booking.type() == BookingDto.Type.WHOLE_VEHICLE, booking.fare(), booking.paymentMethod() == BookingDto.PaymentMethod.CASH, booking.status().name(),
                booking.ticketHold() != null && (booking.ticketHold().status() == ChangeDto.HoldStatus.HELD || booking.ticketHold().status() == ChangeDto.HoldStatus.EXPIRED),
                booking.replacedBy() == null ? null : booking.replacedBy().reference())).toList();
    }
}
