package app.marketplace.carsharing;

import app.marketplace.locations.Places;
import java.time.Instant;
import java.util.UUID;

/** Seats in a shared car have been paid. Published inside the transaction that confirms them. */
public record CarBookingConfirmed(
        String reference, UUID passengerUserId, UUID ownerUserId, Places.Name from, Places.Name to, Instant departsAt, Instant pickupAt, String registrationNumber, String seats) {

    public String route(String language) {
        return route(from, to, language);
    }

    static String route(Places.Name from, Places.Name to, String language) {
        return name(from, language) + " - " + name(to, language);
    }

    static String name(Places.Name place, String language) {
        var own = language.equals("ta") ? place.nameTa() : language.equals("si") ? place.nameSi() : null;
        return own == null ? place.nameEn() : own;
    }
}
