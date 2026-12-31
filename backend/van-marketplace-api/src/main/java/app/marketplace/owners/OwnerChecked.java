package app.marketplace.owners;

import app.marketplace.common.CheckOutcome;
import java.util.UUID;

/**
 * An admin has decided about a company or about its bank account.
 *
 * @param account the last digits of the bank account, or null when it is about the company
 * @param message what the admin wrote, or null
 */
public record OwnerChecked(UUID ownerId, CheckOutcome outcome, String account, String message) {}
