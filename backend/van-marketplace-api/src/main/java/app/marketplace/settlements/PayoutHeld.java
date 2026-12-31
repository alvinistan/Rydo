package app.marketplace.settlements;

import java.util.UUID;

/** An admin stopped the payouts of an owner, or let them go on. */
public record PayoutHeld(UUID ownerId, boolean released) {}
