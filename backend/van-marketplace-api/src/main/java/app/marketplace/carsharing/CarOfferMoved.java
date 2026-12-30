package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * The other side has made an offer or answered one. Published inside the transaction that saves it.
 *
 * @param receiverUserId who has to know: the owner after a move of the passenger, and the other way round
 * @param until          until when the receiver can answer, or the passenger can book the agreed price
 */
public record CarOfferMoved(
        Move move, UUID receiverUserId, boolean toOwner, Places.Name from, Places.Name to, Instant departsAt, int seats, BigDecimal seatPrice, Instant until) {

    public enum Move { OFFER, COUNTER, ACCEPT, REFUSE }

    public String route(String language) {
        return CarBookingConfirmed.route(from, to, language);
    }
}
