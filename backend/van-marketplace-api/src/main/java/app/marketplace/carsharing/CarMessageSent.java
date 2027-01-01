package app.marketplace.carsharing;

import java.util.UUID;

/**
 * The passenger or the owner of a booking has written to the other. Published inside the transaction.
 *
 * @param toOwner whether the owner of the car receives it
 * @param from and text: null for the owner, who may not know yet who travels
 */
public record CarMessageSent(UUID receiverUserId, boolean toOwner, UUID bookingId, String reference, String from, String text) {}
