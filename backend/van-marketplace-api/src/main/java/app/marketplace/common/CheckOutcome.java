package app.marketplace.common;

/** What an admin decided about papers. */
public enum CheckOutcome {
    APPROVED, MORE_INFO, REJECTED, SUSPENDED, RESTORED;

    /** @param decision one of APPROVE, MORE_INFO, REJECT, SUSPEND and RESTORE */
    public static CheckOutcome of(Enum<?> decision) {
        return switch (decision.name()) {
            case "APPROVE" -> APPROVED;
            case "MORE_INFO" -> MORE_INFO;
            case "REJECT" -> REJECTED;
            case "SUSPEND" -> SUSPENDED;
            case "RESTORE" -> RESTORED;
            default -> throw new IllegalArgumentException(decision.name());
        };
    }
}
