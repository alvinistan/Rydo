import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/search.dart';
import 'car_location.dart';

/// Everything an owner sees of the own trips hangs on this. One change can move several trips, so all load again.
final rideChanges = Provider<Object>((ref) {
  ref.watch(sessionProvider.select((session) => session.value));
  return Object();
});

final carSharingOpenProvider = FutureProvider.autoDispose<bool>(
  (ref) async => (await ref.watch(apiProvider).carSharing.getCarSharingStatus()).open,
  retry: (_, _) => null,
);

final ridesProvider = FutureProvider.autoDispose<({List<CarTrip> rides, List<CarTripPlan> plans})>((ref) async {
  ref.watch(rideChanges);
  final trips = ref.watch(apiProvider).carSharingTrips;
  final rides = await trips.listMyCarTrips();
  if (ref.mounted) ref.read(drivingProvider.notifier).seen(rides);
  return (rides: rides, plans: await trips.listCarTripPlans());
}, retry: (_, _) => null);

final rideProvider = FutureProvider.autoDispose.family<CarTrip, String>((ref, id) async {
  ref.watch(rideChanges);
  final ride = await ref.watch(apiProvider).carSharingTrips.getMyCarTrip(id: id);
  if (ref.mounted) ref.read(drivingProvider.notifier).seen([ride]);
  return ride;
}, retry: (_, _) => null);

final planProvider = FutureProvider.autoDispose.family<CarTripPlan, String>((ref, id) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).carSharingTrips.getCarTripPlan(id: id);
}, retry: (_, _) => null);

typedef Times = ({DateTime departs, DateTime arrives});

/// Cars with what stops each of them at this time, and the limits that the admin set.
final choicesProvider = FutureProvider.autoDispose.family<CarTripChoices, Times>((ref, times) {
  ref.watch(rideChanges);
  return ref
      .watch(apiProvider)
      .carSharingTrips
      .getCarTripChoices(departsAt: times.departs.toUtc().toIso8601String(), arrivesAt: times.arrives.toUtc().toIso8601String());
}, retry: (_, _) => null);

/// Distance and time by road between two places.
final roadProvider = FutureProvider.autoDispose.family<RoadTravel, ({String from, String to})>(
  (ref, way) => ref.watch(apiProvider).routes.getRoadTravel(from: way.from, to: way.to),
  retry: (_, _) => null,
);

final carOffersProvider = FutureProvider.autoDispose.family<List<CarOffer>, ({Search search, String? via})>(
  (ref, asked) => ref
      .watch(apiProvider)
      .carSharingTrips
      .searchCarTrips(
        from: asked.search.from, to: asked.search.to, via: asked.via, date: Format.isoDay(asked.search.day), passengers: asked.search.people),
  retry: (_, _) => null,
);

/// The days of the next month that have cars, with the lowest price of each.
final carDaysProvider = FutureProvider.autoDispose.family<List<CarTripDay>, ({String from, String to, String? via, int people})>(
  (ref, way) => ref
      .watch(apiProvider)
      .carSharingTrips
      .listCarTripDays(from: way.from, to: way.to, via: way.via, date: Format.isoDay(Format.today()), passengers: way.people),
  retry: (_, _) => null,
);

final carOfferProvider = FutureProvider.autoDispose.family<CarOfferDetail, String>((ref, id) {
  // Others book at the same time.
  _lookAgain(ref);
  return ref.watch(apiProvider).carSharingTrips.getCarOffer(id: id);
}, retry: (_, _) => null);

/// Seats that this person has booked in shared cars.
final carBookingsProvider = FutureProvider.autoDispose<List<CarBooking>>((ref) {
  ref.watch(sessionProvider.select((session) => session.value));
  return ref.watch(apiProvider).carSharingBookings.listCarBookings();
}, retry: (_, _) => null);

final carBookingProvider = FutureProvider.autoDispose.family<CarBooking, String>((ref, id) {
  ref.watch(sessionProvider.select((session) => session.value));
  return ref.watch(apiProvider).carSharingBookings.getCarBooking(id: id);
}, retry: (_, _) => null);

/// Who has paid for a seat on my trip.
final ridePeopleProvider = FutureProvider.autoDispose.family<List<CarTripPassenger>, String>((ref, id) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).carSharingBookings.listCarTripPassengers(id: id);
}, retry: (_, _) => null);

/// What the shared trips of this owner bring after the commission.
final carEarningsProvider = FutureProvider.autoDispose<CarEarnings>((ref) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).carSharingBookings.getCarEarnings();
}, retry: (_, _) => null);

/// The next payout of this owner and the earlier ones.
final carPayoutsProvider = FutureProvider.autoDispose<CompanyEarnings>((ref) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).payouts.getCarPayouts();
}, retry: (_, _) => null);

final carPayoutProvider = FutureProvider.autoDispose.family<PayoutDetail, String>((ref, id) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).payouts.getMyCarPayout(id: id);
}, retry: (_, _) => null);

/// Every price offer hangs on this, on both sides.
final offerChanges = Provider<Object>((ref) {
  ref.watch(sessionProvider.select((session) => session.value));
  return Object();
});

/// The other side answers at any time.
void _lookAgain(Ref ref) {
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

/// The offers for the trips of this owner, or those that this person made as a passenger.
final priceOffersProvider = FutureProvider.autoDispose.family<List<CarPriceOffer>, bool>((ref, owner) {
  ref.watch(offerChanges);
  _lookAgain(ref);
  final offers = ref.watch(apiProvider).carSharingPriceOffers;
  return owner ? offers.listReceivedCarPriceOffers() : offers.listMyCarPriceOffers();
}, retry: (_, _) => null);

final priceOfferProvider = FutureProvider.autoDispose.family<CarPriceOffer, ({String id, bool owner})>((ref, one) {
  ref.watch(offerChanges);
  _lookAgain(ref);
  final offers = ref.watch(apiProvider).carSharingPriceOffers;
  return one.owner ? offers.getReceivedCarPriceOffer(id: one.id) : offers.getMyCarPriceOffer(id: one.id);
}, retry: (_, _) => null);

/// Whether the passenger can book at this price now.
bool isAgreed(CarPriceOffer offer) => offer.status == CarPriceOfferStatus.accepted && offer.bookingId == null;
