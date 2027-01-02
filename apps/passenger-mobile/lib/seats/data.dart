import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

import 'search.dart';

/// The version of the text "noticeText". The server accepts only the current one.
const transferNotice = '2026-12';

final placeProvider = FutureProvider.family<PlaceName, String>((ref, id) => ref.watch(apiProvider).places.getPlace(id: id), retry: (_, _) => null);

Future<List<TripOffer>> _search(Ref ref, Search search) =>
    ref.watch(apiProvider).trips.searchTrips(from: search.from, to: search.to, date: Format.isoDay(search.day), passengers: search.people);

/// Vans with a seat for everyone.
final offersProvider = FutureProvider.autoDispose.family<List<TripOffer>, Search>((ref, search) async {
  final offers = await _search(ref, search);
  return [
    for (final offer in offers)
      if (offer.seatPrice != null && offer.freeSeats >= search.people) offer,
  ];
}, retry: (_, _) => null);

/// Whole vans with a fixed price for one group.
final fullVansProvider = FutureProvider.autoDispose.family<List<TripOffer>, Search>((ref, search) async {
  final offers = await _search(ref, search);
  return [
    for (final offer in offers)
      if (offer.wholeVehiclePrice != null && offer.seats >= search.people) offer,
  ];
}, retry: (_, _) => null);

final offerProvider = FutureProvider.autoDispose.family<TripOfferDetail, String>((ref, id) {
  // Others book at the same time.
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).trips.getTripOffer(id: id);
}, retry: (_, _) => null);

typedef Catalogue = ({List<VehicleCategory> sizes, List<VehicleFeature> comforts});

final catalogueProvider = FutureProvider<Catalogue>((ref) async {
  final catalogue = ref.watch(apiProvider).vehicleCatalogue;
  final (sizes, comforts) = await (catalogue.listVehicleCategories(), catalogue.listVehicleFeatures()).wait;
  return (sizes: sizes, comforts: comforts);
}, retry: (_, _) => null);

/// A provider that watches this starts again when another person logs in.
void _forThisPerson(Ref ref) => ref.watch(sessionProvider.select((session) => session.value));

final bookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) {
  _forThisPerson(ref);
  return ref.watch(apiProvider).bookings.listBookings();
}, retry: (_, _) => null);

final bookingProvider = FutureProvider.autoDispose.family<Booking, String>((ref, id) {
  _forThisPerson(ref);
  return ref.watch(apiProvider).bookings.getBooking(id: id);
}, retry: (_, _) => null);

final ticketsProvider = FutureProvider.autoDispose.family<List<Ticket>, String>((ref, id) {
  _forThisPerson(ref);
  return ref.watch(apiProvider).tickets.listTickets(id: id);
}, retry: (_, _) => null);

final refundsProvider = FutureProvider.autoDispose.family<List<Refund>, ({String booking, bool car})>((ref, of) {
  _forThisPerson(ref);
  // The money is sent soon after a booking ends.
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final refunds = ref.watch(apiProvider).refunds;
  return of.car ? refunds.listCarBookingRefunds(id: of.booking) : refunds.listBookingRefunds(id: of.booking);
}, retry: (_, _) => null);

/// What the passenger pays the driver, and the receipts.
final cashProvider = FutureProvider.autoDispose.family<BookingCash, String>((ref, booking) {
  _forThisPerson(ref);
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).cash.getBookingCash(id: booking);
}, retry: (_, _) => null);

/// Trips that a moved passenger can take instead.
final otherTripsProvider = FutureProvider.autoDispose.family<List<OtherTrip>, String>((ref, booking) {
  _forThisPerson(ref);
  // Others book at the same time.
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).movingPassengers.listOtherTrips(id: booking);
}, retry: (_, _) => null);

/// Own held tickets, the newest first.
final ticketHoldsProvider = FutureProvider.autoDispose<List<TicketHold>>((ref) {
  _forThisPerson(ref);
  return ref.watch(apiProvider).movingAndHoldingTickets.listTicketHolds();
}, retry: (_, _) => null);

/// Trips that a booking can move to, or that a token can be used for.
final changeTripsProvider = FutureProvider.autoDispose.family<ChangeTrips, ({String? booking, String? token, String? day})>((ref, of) {
  _forThisPerson(ref);
  // Others book at the same time.
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final tickets = ref.watch(apiProvider).movingAndHoldingTickets;
  return of.booking != null ? tickets.listChangeTrips(id: of.booking!, date: of.day) : tickets.listTokenTrips(token: of.token!, date: of.day);
}, retry: (_, _) => null);

/// Extra charges of a hired van, the newest first.
final chargesProvider = FutureProvider.autoDispose.family<List<Charge>, String>((ref, booking) {
  _forThisPerson(ref);
  // The company may ask at any time during the trip.
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).extraCharges.listBookingCharges(id: booking);
}, retry: (_, _) => null);

final hireRequestsProvider = FutureProvider.autoDispose<List<HireRequest>>((ref) {
  _forThisPerson(ref);
  return ref.watch(apiProvider).fullVanHire.listHireRequests();
}, retry: (_, _) => null);

final hireRequestProvider = FutureProvider.autoDispose.family<HireRequest, String>((ref, id) {
  _forThisPerson(ref);
  // Owners may answer at any time.
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).fullVanHire.getHireRequest(id: id);
}, retry: (_, _) => null);
