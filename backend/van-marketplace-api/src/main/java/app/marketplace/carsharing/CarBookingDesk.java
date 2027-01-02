package app.marketplace.carsharing;

import app.marketplace.common.audit.AuditRecorder;
import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Bookings of shared cars for the page where the team manages all bookings. Only for admins: whoever calls this checks
 * the role and asks for a confirmation before {@link #cancel}.
 */
@Service
@Transactional
public class CarBookingDesk {

    /**
     * @param status the same names as in the API
     * @param paid what the passenger paid, with the service fee. 0 before the payment
     * @param refunded what the passenger got back of it
     */
    public record Booking(
            UUID id, String reference, UUID passengerUserId, String status, Places.Name from, Places.Name to, Instant departsAt, String registrationNumber,
            List<String> seats, BigDecimal total, BigDecimal paid, BigDecimal refunded, Instant createdAt) {}

    /**
     * @param what a CarRecordStep of the API
     * @param who a CarRecordWho of the API
     * @param name null when there is no name
     * @param amount null for steps without money
     */
    public record Entry(Instant at, String what, String who, String name, BigDecimal amount) {}

    /** @param percent of what was paid */
    public record Back(BigDecimal percent, BigDecimal refund) {}

    private final CarDesk desk;
    private final CarBookings bookings;
    private final AuditRecorder audit;

    CarBookingDesk(CarDesk desk, CarBookings bookings, AuditRecorder audit) {
        this.desk = desk;
        this.bookings = bookings;
        this.audit = audit;
    }

    /** Newest first. */
    @Transactional(readOnly = true)
    public List<Booking> ofPassenger(UUID userId) {
        return desk.ofPassenger(userId);
    }

    @Transactional(readOnly = true)
    public Optional<Booking> find(UUID bookingId) {
        return desk.booking(bookingId);
    }

    @Transactional(readOnly = true)
    public Optional<Booking> find(String reference) {
        return desk.booking(reference);
    }

    /** What happened to the booking and its money, oldest first. */
    @Transactional(readOnly = true)
    public List<Entry> history(UUID bookingId) {
        return desk.booking(bookingId).map(booking -> desk.trail(booking.reference()).steps()).orElse(List.of()).stream()
                .map(step -> new Entry(step.at(), step.what().name(), step.who().name(), step.name(), step.amount())).toList();
    }

    /**
     * @param percent how much comes back, or null for the terms under which the booking was made
     * @return empty when the booking cannot be cancelled any more
     */
    @Transactional(readOnly = true)
    public Optional<Back> refundNow(UUID bookingId, BigDecimal percent) {
        return bookings.teamRefund(bookingId, checked(percent));
    }

    /**
     * Ends one booking, sends the money back and tells the passenger and the owner.
     *
     * @param percent how much comes back, or null for the terms under which the booking was made
     * @param expected the refund that the admin has confirmed, from {@link #refundNow}. Without a payment it is not looked at
     */
    public void cancel(UUID bookingId, BigDecimal percent, BigDecimal expected, String reason) {
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_NEEDED", "Say why the booking is cancelled.");
        }
        bookings.cancelByTeam(bookingId, checked(percent), expected);
        var after = new HashMap<String, Object>();
        after.put("status", "CANCELLED");
        after.put("refund", expected);
        after.put("ownPercent", percent);
        after.put("reason", reason.strip());
        audit.record(new AuditRecorder.Entry(CurrentUser.id(), "ADMIN", "CANCEL", "CAR_BOOKING", bookingId, null, after));
    }

    private static BigDecimal checked(BigDecimal percent) {
        if (percent != null && (percent.signum() < 0 || percent.compareTo(BigDecimal.valueOf(100)) > 0)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "PERCENT_WRONG", "The part that comes back is between 0 and 100 percent.");
        }
        return percent;
    }
}
