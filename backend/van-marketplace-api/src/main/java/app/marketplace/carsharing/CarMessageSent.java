package app.marketplace.carsharing;

import java.util.UUID;

/**
 * The passenger or the owner of a booking has written to the other. Published inside the transaction.
 *
 * @param toOwner whether the owner of the car receives it
 */
public record CarMessageSent(UUID receiverUserId, boolean toOwner, UUID bookingId, String from, String text) {}
