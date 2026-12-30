import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/search.dart';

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
  return (rides: await trips.listMyCarTrips(), plans: await trips.listCarTripPlans());
}, retry: (_, _) => null);

final rideProvider = FutureProvider.autoDispose.family<CarTrip, String>((ref, id) {
  ref.watch(rideChanges);
  return ref.watch(apiProvider).carSharingTrips.getMyCarTrip(id: id);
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

final carOffersProvider = FutureProvider.autoDispose.family<List<CarOffer>, Search>(
  (ref, search) => ref
      .watch(apiProvider)
      .carSharingTrips
      .searchCarTrips(from: search.from, to: search.to, date: Format.isoDay(search.day), passengers: search.people),
  retry: (_, _) => null,
);

final carOfferProvider = FutureProvider.autoDispose.family<CarOfferDetail, String>((ref, id) {
  // Others book at the same time.
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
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
