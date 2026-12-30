package app.marketplace.owners;

import java.util.UUID;

/** A company sent new bank details. The owner gets a message, in case it was somebody else. */
public record BankAccountSent(UUID userId, String lastDigits) {}
