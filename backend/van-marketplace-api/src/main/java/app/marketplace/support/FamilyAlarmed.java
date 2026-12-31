package app.marketplace.support;

import app.marketplace.carsharing.CarSafety;

/**
 * Somebody in a shared car reported an emergency and has named a person to tell. Published inside the transaction that saves it.
 *
 * @param phone of the person to tell
 * @param locale of the traveller, because the other one has no account
 * @param link to follow the car, or null
 */
public record FamilyAlarmed(String phone, String locale, String traveller, String travellerPhone, CarSafety.Ride ride, String link) {}
