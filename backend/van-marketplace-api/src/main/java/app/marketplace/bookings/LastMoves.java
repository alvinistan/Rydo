package app.marketplace.bookings;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** The last move of a paid booking, for those who divide the money that is left after it. */
@Service
@Transactional(readOnly = true)
public class LastMoves {

    /**
     * One moved booking.
     *
     * @param firstOwnerId the company where the passenger booked
     * @param ownPrice     what the company of the new trip charges for the same seats
     * @param policyId     the rule for the price difference when the booking was moved, or the present one when there was none
     * @param finished     true when the trip is over, so that nothing about the booking can change any more
     */
    public record Move(
            UUID id, UUID bookingId, String reference, UUID firstOwnerId, UUID ownerId, BigDecimal ownPrice, BigDecimal receives, BigDecimal difference,
            UUID policyId, boolean finished, Instant movedAt) {}

    private static final String SELECT = """
            SELECT * FROM (
              SELECT DISTINCT ON (m.booking_id) m.id, m.booking_id, b.reference, o.owner_id AS first_owner_id, n.owner_id, m.receiver_list_amount AS own_price,
                m.provider_amount AS receives, m.difference_amount AS difference,
                COALESCE(t.difference_rule_id, (business_rule('TRANSFER_DIFFERENCE', f.owner_id, f.product_type, now())).id) AS policy_id,
                b.status IN ('COMPLETED','NO_SHOW') OR b.status = 'CANCELLED' AND n.status IN ('COMPLETED','CANCELLED') AS finished, m.created_at AS moved_at
              FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id JOIN bookings b ON b.id = m.booking_id
                JOIN trips o ON o.id = b.original_trip_id JOIN trips n ON n.id = b.trip_id JOIN trips f ON f.id = m.from_trip_id
              ORDER BY m.booking_id, m.created_at DESC, m.to_trip_id = b.trip_id DESC) x\s""";

    private final JdbcClient jdbc;

    LastMoves(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The newest first. */
    public List<Move> recent(int most) {
        return jdbc.sql(SELECT + "ORDER BY moved_at DESC LIMIT ?").param(most).query(Move.class).list();
    }

    /** Until the end of the transaction the booking stays as it is. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Optional<Move> forChange(UUID bookingId) {
        jdbc.sql("SELECT id FROM bookings WHERE id = ? FOR UPDATE").param(bookingId).query(UUID.class).optional();
        return jdbc.sql(SELECT + "WHERE booking_id = ?").param(bookingId).query(Move.class).optional();
    }
}
