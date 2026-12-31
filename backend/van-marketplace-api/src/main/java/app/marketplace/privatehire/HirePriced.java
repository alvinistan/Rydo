package app.marketplace.privatehire;

import app.marketplace.locations.Places;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** A company has sent its price for a request. */
public record HirePriced(
        UUID requestId, UUID passengerUserId, String company, BigDecimal price, Places.Name from, Places.Name to, Instant departsAt, Instant chooseBy) {}
