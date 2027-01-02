package app.marketplace.support;

/**
 * Nobody of the team has taken an emergency yet. Published once for each phone of the team, inside the transaction that counts it.
 *
 * @param reference of the conversation. Nothing about the person, because text messages can be read by others
 */
public record EmergencyWaits(String phone, String locale, String reference) {}
