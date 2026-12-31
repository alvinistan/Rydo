package app.marketplace.support;

import java.util.UUID;

/** The team wrote to the company of a trip about a complaint. Published inside the transaction of the message. */
public record CompanyAsked(UUID ticketId, String bookingReference, UUID ownerId, String text) {}
