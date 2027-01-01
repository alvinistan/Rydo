import 'package:mobile_core/mobile_core.dart';

/// Why a trip cannot go on sale.
String problemText(Texts texts, String problem) => switch (problem) {
  'IN_THE_PAST' => texts.errorRidePast,
  'CLOSED' => texts.errorRideClosed,
  'OWNER_NOT_APPROVED' => texts.errorRideOwner,
  'CAR_NOT_APPROVED' => texts.errorRideCar,
  'CAR_PAPERS_END' => texts.errorRidePapers,
  'DRIVER_NOT_APPROVED' => texts.errorRideDriver,
  'LICENCE_ENDS' => texts.errorRideLicence,
  'DRIVER_AWAY' => texts.errorRideAway,
  'BUSY' => texts.errorRideBusy,
  'TOO_MANY_SEATS' => texts.errorRideSeats,
  'DETOUR_TOO_LONG' => texts.errorRideDetour,
  'PRICE_TOO_LOW' => texts.errorRideLow,
  'SEATS_BOOKED' => texts.errorRideSold,
  'PRICE_TOO_HIGH' => texts.errorRideHigh,
  _ => texts.errorBody,
};

/// The same codes as in apps/passenger-web/src/rides/rides.ts.
String rideErrorText(Texts texts, Object error) {
  const refused = 'CAR_TRIP_';
  return switch (errorCode(error)) {
    final code? when code.startsWith(refused) => problemText(texts, code.substring(refused.length)),
    'CAR_SHARING_CLOSED' => texts.rideClosedTitle,
    'TRIP_NOT_ON_SALE' => texts.rideGone,
    'CAR_SHARING_BARRED' => texts.errorRideBarred,
    'PLACE_TOO_FAR' => texts.errorPlaceFar,
    'PLACE_THERE' => texts.errorPlaceThere,
    'PLACE_ASKED' => texts.errorPlaceAsked,
    'TOO_MANY_PLACES' => texts.errorPlaceMany,
    'PLACE_ANSWERED' => texts.errorPlaceAnswered,
    'RETURN_TOO_EARLY' => texts.errorRideBack,
    'STOPS_WRONG' => texts.errorRideStops,
    'TIMES_WRONG' => texts.errorTripTimes,
    'OWN_TRIP' => texts.errorRideOwn,
    'PRICE_CHANGED' => texts.errorRidePrice,
    'WOMEN_ONLY' => texts.rideAllWomenNeeded,
    'OFFER_NOT_AGREED' || 'OFFER_NOT_FOUND' => texts.errorOfferOver,
    'OFFER_BOOKED' => texts.errorOfferBooked,
    'OFFER_SEATS_WRONG' => texts.errorOfferCount,
    'TRIP_HAS_BOOKINGS' => texts.errorRideKept,
    'TRIP_HAS_PASSENGERS' => texts.errorRidePaid,
    'TRIP_HAS_NO_PASSENGERS' => texts.errorGoNobody,
    'TOO_EARLY_TO_START' => texts.errorGoEarly,
    'TOO_EARLY_TO_FINISH' => texts.errorGoFinishEarly,
    'PASSENGERS_CHANGED' => texts.errorGoChanged,
    'REVIEW_CLOSED' => texts.rateOver,
    'REVIEW_WRITTEN' => texts.rateWritten,
    'BOARDING_CLOSED' => texts.errorBoarding,
    'TICKET_USED' => texts.errorTicketUsed,
    'TICKET_WRONG' => texts.errorTicketWrong,
    'TICKET_CANCELLED' => texts.errorTicketCancelled,
    'SAME_PLACE' => texts.errorTripSamePlace,
    'PLACE_UNKNOWN' => texts.errorTripPlace,
    'TRIP_STATUS_WRONG' || 'TRIP_NOT_POSSIBLE' => texts.errorTripChanged,
    'TRIP_NOT_FOUND' || 'PLAN_NOT_FOUND' => texts.notFoundTitle,
    'VEHICLE_NOT_FOUND' => texts.errorRideCarNone,
    'SERVICE_DATES_WRONG' => texts.errorServiceDates,
    'REGISTRATION_INCOMPLETE' || 'NO_COMPANY' => texts.errorRideUnregistered,
    _ => errorText(texts, error),
  };
}

/// The same codes as in apps/passenger-web/src/rides/offers.ts.
String offerErrorText(Texts texts, Object error) => switch (errorCode(error)) {
  'OFFER_OUT_OF_RANGE' => texts.errorOfferRange,
  'OFFER_EXISTS' => texts.errorOfferExists,
  'TOO_MANY_OFFERS' => texts.errorOfferMany,
  'NOT_ENOUGH_SEATS' => texts.errorOfferSeats,
  'NOT_YOUR_TURN' => texts.errorOfferTurn,
  'NO_MORE_COUNTER_OFFERS' => texts.offerLastWord,
  'OFFER_EXPIRED' || 'OFFER_CLOSED' => texts.errorOfferOver,
  'OFFER_NOT_FOUND' => texts.notFoundTitle,
  'NEGOTIATION_CLOSED' => texts.errorOfferFixed,
  'PRICE_CHANGED' => texts.errorOfferChanged,
  'OWN_TRIP' => texts.errorOfferOwn,
  _ => rideErrorText(texts, error),
};

const wishList = CarJourneyWishesItem.values;

String wishText(Texts texts, String wish) => switch (wish) {
  'NO_SMOKING' => texts.rideNoSmoking,
  'PETS_WELCOME' => texts.ridePets,
  'QUIET' => texts.rideQuiet,
  _ => texts.rideWomen,
};

String wishesText(Texts texts, Iterable<String> wishes) =>
    wishes.isEmpty ? texts.ownNone : wishes.map((wish) => wishText(texts, wish)).join(', ');

/// "1 for each person, 20 kg each"
String luggageText(Texts texts, int? bags, int? kg) => switch ((bags ?? 0, kg)) {
  (0, _) => texts.ownNone,
  (final bags, null) => texts.rideBagsEach('$bags'),
  (final bags, final kg?) => texts.rideBagsKg('$bags', '$kg'),
};

String carName(CarOffer offer) => offer.year == null ? offer.car : '${offer.car}, ${offer.year}';
