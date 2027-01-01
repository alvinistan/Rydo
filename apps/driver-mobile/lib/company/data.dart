import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

import '../profile.dart';

/// What an owner has registered. The same company as on the company website.
class OwnCompany {
  const OwnCompany(this.company, this.vehicles, this.drivers);

  final Company company;
  final List<Vehicle> vehicles;
  final List<Driver> drivers;

  /// The owner as a driver, also while the invitation to the own number waits.
  Driver? get me => drivers.where((driver) => driver.state != DriverState.inactive && (driver.self || driver.phone == company.phone)).firstOrNull;

  bool get maySell => company.status == CompanyStatus.verified && !company.carSharingOnly;

  Vehicle? vehicle(String id) => vehicles.where((vehicle) => vehicle.id == id).firstOrNull;
}

/// Null for somebody who has registered nothing.
final ownCompanyProvider = FutureProvider.autoDispose<OwnCompany?>((ref) async {
  ref.watch(sessionProvider.select((session) => session.value));
  // The owner is one of the drivers, and sends the own papers on another screen.
  ref.watch(driverProfileProvider.select((driver) => (driver.value?.joined, driver.value?.verificationStatus)));
  final api = ref.watch(apiProvider);
  final Company company;
  try {
    company = await api.myCompany.getCompany();
  } catch (e) {
    if (errorCode(e) == 'NO_COMPANY') return null;
    rethrow;
  }
  final (vehicles, drivers) = await (api.vehicles.listVehicles(), api.drivers.listDrivers()).wait;
  return OwnCompany(company, vehicles, drivers);
}, retry: (_, _) => null);

final hireLeadsProvider = FutureProvider.autoDispose<List<HireRequest>>((ref) {
  // Requests end, and passengers accept a price at any time.
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).fullVanHire.listHireLeads();
}, retry: (_, _) => null);

final hireVansProvider = FutureProvider.autoDispose.family<List<HireVanChoice>, String>(
  (ref, lead) => ref.watch(apiProvider).fullVanHire.listHireVans(id: lead),
  retry: (_, _) => null,
);

final tripSeatsProvider = FutureProvider.autoDispose.family<TripSeats, String>(
  (ref, trip) => ref.watch(apiProvider).trips.getTripSeats(id: trip),
  retry: (_, _) => null,
);

final roadProvider = FutureProvider.autoDispose.family<RoadTravel, (String, String)>(
  (ref, places) => ref.watch(apiProvider).routes.getRoadTravel(from: places.$1, to: places.$2),
  retry: (_, _) => null,
);

final vansForTripProvider = FutureProvider.autoDispose.family<List<TripVanChoice>, (DateTime, DateTime)>(
  (ref, times) => ref.watch(apiProvider).trips.listVansForTrip(departsAt: times.$1.toIso8601String(), arrivesAt: times.$2.toIso8601String()),
  retry: (_, _) => null,
);

final movePlanProvider = FutureProvider.autoDispose.family<MovePlan, String>((ref, trip) {
  // Passengers book, and those who were moved answer.
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).movingPassengers.getMovePlan(id: trip);
}, retry: (_, _) => null);

/// Trips with less than half of the seats sold whose passengers can still be moved.
final fewSeatsProvider = FutureProvider.autoDispose<List<MovePlan>>((ref) async {
  final api = ref.watch(apiProvider);
  final now = DateTime.now();
  final few = [
    for (final trip in await api.trips.listTrips())
      if (trip.status == TripStatus.published &&
          trip.lockedMode != TripLockedMode.privateOnly &&
          trip.mode != TripMode.privateOnly &&
          trip.departsAt.isAfter(now) &&
          trip.seatsBooked > 0 &&
          trip.seatsBooked * 2 < trip.seats)
        trip.id,
  ];
  final plans = await Future.wait([for (final id in few) api.movingPassengers.getMovePlan(id: id)]);
  return [
    for (final plan in plans)
      if (plan.problem == null) plan,
  ];
}, retry: (_, _) => null);

/// What the platform keeps and what the company gets, in whole cents.
({num commission, num rest}) shares(num sum, num percent) {
  final commission = (sum * percent).round() / 100;
  return (commission: commission, rest: ((sum - commission) * 100).round() / 100);
}

/// The failures that only a company can meet.
String companyError(Texts texts, Object error) => switch (errorCode(error)) {
  'BUSINESS_DETAILS_NEEDED' => texts.errorNeeded,
  'CAR_SHARING_ONLY' => texts.ownAddVans,
  'COMPANY_NOT_VERIFIED' => texts.errorTripCompany,
  'VEHICLE_BUSY' => texts.errorTripVanBusy,
  'DRIVER_BUSY' => texts.errorTripDriverBusy,
  'DRIVER_CANNOT_DRIVE' => texts.errorTripDriver,
  'VEHICLE_CANNOT_TRAVEL' => texts.errorTripVan,
  'TIMES_WRONG' => texts.errorTripTimes,
  'STOPS_WRONG' => texts.errorTripStops,
  'PLACE_UNKNOWN' => texts.errorTripPlace,
  'SAME_PLACE' => texts.errorTripSamePlace,
  'TRIP_STATUS_WRONG' => texts.errorTripChanged,
  'VAN_NOT_FREE' => texts.leadNoVan,
  'REQUEST_ENDED' || 'HIRE_NOT_FOUND' || 'REQUEST_BEING_PAID' || 'QUOTE_GONE' => texts.errorHireEnded,
  'ALREADY_ANSWERED' => texts.errorLeadAnswered,
  'QUOTE_TAKEN' => texts.errorLeadTaken,
  'TRANSFERS_OFF' => texts.moveOff,
  'NO_PASSENGERS' => texts.moveNobody,
  'TOO_LATE' => texts.moveTooLate,
  'SEAT_IN_USE' => texts.errorSeatInUse,
  'SEATS_CHANGED' || 'SEATS_WRONG' => texts.errorSeatsChanged,
  'SEATS_FIXED' => texts.errorSeatsFixed,
  'NO_SEATS_OPEN' => texts.errorNoSeatsOpen,
  'NO_SEATS' => texts.errorNoSeats,
  _ => errorText(texts, error),
};
