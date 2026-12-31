package app.marketplace.support;

import java.util.UUID;

/** The team answered somebody who asked for help. Published inside the transaction of the answer. */
public record HelpAnswered(UUID ticketId, String reference, UUID userId, Side side, String text) {

    public enum Side { PASSENGER, DRIVER, CAR_OWNER }
}
