import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';

enum Often { once, back, weekly }

class StopRow {
  StopRow({this.place, this.time, this.pickup = true, this.dropoff = true});

  PlaceName? place;
  TimeOfDay? time;
  bool pickup;
  bool dropoff;
}

/// A trip while the owner writes it. The same rules as in apps/passenger-web/src/rides/rides.ts.
class RideDraft {
  RideDraft();

  RideDraft.ride(CarTrip ride)
    : from = ride.from,
      to = ride.to,
      day = DateUtils.dateOnly(Format.there(ride.departsAt)),
      leaves = clock(ride.departsAt),
      arrives = clock(ride.arrivesAt),
      vehicleId = ride.vehicleId,
      negotiable = ride.negotiable {
    // The start and the end are not stops on the way.
    for (final stop in ride.stops.sublist(1, ride.stops.length - 1)) {
      stops.add(StopRow(place: stop.place, time: clock(stop.at), pickup: stop.pickup, dropoff: stop.dropoff));
    }
    wishes.addAll(ride.wishes.map((wish) => CarJourneyWishesItem.fromJson(wish.value)));
  }

  RideDraft.plan(CarTripPlan plan)
    : often = Often.weekly,
      day = DateTime.parse(plan.startsOn),
      until = DateTime.tryParse(plan.endsOn ?? ''),
      leaves = clockOf(plan.leaves),
      vehicleId = plan.journey.vehicleId,
      negotiable = plan.journey.negotiable {
    final departs = Format.moment(day!, leaves!);
    TimeOfDay after(int minutes) => clock(departs.add(Duration(minutes: minutes)));
    PlaceName? place(String id) => plan.places.where((place) => place.id == id).firstOrNull;
    from = place(plan.journey.fromId);
    to = place(plan.journey.toId);
    arrives = after(plan.journey.minutes);
    for (final stop in plan.journey.stops) {
      stops.add(StopRow(place: place(stop.placeId), time: after(stop.minutes), pickup: stop.pickup, dropoff: stop.dropoff));
    }
    weekdays.addAll(plan.weekdays);
    wishes.addAll(plan.journey.wishes);
  }

  PlaceName? from;
  PlaceName? to;

  /// For a weekly trip the first day.
  DateTime? day;
  TimeOfDay? leaves;

  /// Null while the estimate of the road is used.
  TimeOfDay? arrives;
  final stops = <StopRow>[];
  Often often = Often.once;
  DateTime? backDay;
  TimeOfDay? backLeaves;
  final weekdays = <int>{};

  /// Null: no last day.
  DateTime? until;
  String? vehicleId;
  final wishes = <CarJourneyWishesItem>{};
  bool negotiable = true;

  bool get samePlace => from != null && from!.id == to?.id;

  /// Departure and arrival. An arrival before the departure on the clock is on the next day.
  Times? times(int? roadMinutes) {
    if (day == null || leaves == null) return null;
    final departs = Format.moment(day!, leaves!);
    if (arrives != null) return (departs: departs, arrives: next(departs.add(const Duration(minutes: 1)), arrives!));
    return roadMinutes == null ? null : (departs: departs, arrives: departs.add(Duration(minutes: roadMinutes < 1 ? 1 : roadMinutes)));
  }

  DateTime? get returnsAt => often == Often.back && backDay != null && backLeaves != null ? Format.moment(backDay!, backLeaves!) : null;

  bool get timed => switch (often) {
    Often.once => true,
    Often.back => returnsAt != null,
    Often.weekly => weekdays.isNotEmpty,
  };

  /// What the server needs, or null while something is missing.
  CarJourney? journey(Times? times, {int? seats, num? price, int? detour, int? bags, int? bagKg}) {
    if (from == null || to == null || samePlace || times == null || vehicleId == null) return null;
    if (seats == null || price == null || detour == null || bags == null) return null;
    if (stops.any((stop) => stop.place == null || stop.time == null || (!stop.pickup && !stop.dropoff))) return null;
    int minutes(DateTime until) => until.difference(times.departs).inMinutes;
    return CarJourney(
      fromId: from!.id,
      toId: to!.id,
      minutes: minutes(times.arrives),
      stops: [
        for (final stop in stops)
          CarStopInput(placeId: stop.place!.id, pickup: stop.pickup, dropoff: stop.dropoff, minutes: minutes(next(times.departs, stop.time!))),
      ]..sort((a, b) => a.minutes.compareTo(b.minutes)),
      vehicleId: vehicleId!,
      seats: seats,
      seatPrice: price,
      negotiable: negotiable,
      detourKm: detour,
      bags: bags,
      bagKg: bagKg,
      wishes: wishes.toList(),
    );
  }

  static TimeOfDay clock(DateTime moment) => TimeOfDay.fromDateTime(Format.there(moment));

  /// Reads "07:00".
  static TimeOfDay clockOf(String text) {
    final parts = text.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  /// Writes "07:00".
  static String clockText(TimeOfDay time) => '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';

  /// The first time from this moment on that the clock shows this time.
  static DateTime next(DateTime from, TimeOfDay time) {
    final sameDay = Format.moment(Format.there(from), time);
    return sameDay.isBefore(from) ? sameDay.add(const Duration(days: 1)) : sameDay;
  }
}

/// A whole number in this range, or null.
int? whole(String text, int from, int to) {
  final number = RegExp(r'^\d+$').hasMatch(text.trim()) ? int.tryParse(text.trim()) : null;
  return number != null && number >= from && number <= to ? number : null;
}

/// "4,500" or "4500.50", or null. The same rule as amount() of the websites.
num? amount(String text) {
  final plain = text.replaceAll(RegExp(r'[,\s]'), '');
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(plain)) return null;
  final number = num.parse(plain);
  return number >= 1 ? number : null;
}

/// What the owner gets when all seats are sold, in whole cents.
({num sum, num commission, num rest}) earnings(num price, int seats, num percent) {
  final sum = price * seats;
  final commission = (sum * percent).round() / 100;
  return (sum: sum, commission: commission, rest: ((sum - commission) * 100).round() / 100);
}

/// From one hour before departure until the owner has finished the trip. Without passengers there is nothing to do.
bool isRunning(CarTrip ride, DateTime now) =>
    ride.status == CarTripStatus.inProgress || (ride.status == CarTripStatus.published && ride.bookedSeats > 0 && !ride.startsFrom.isAfter(now));

/// The trip that the owner thinks of next, also a day of a weekly trip.
CarTrip? nextRide(List<CarTrip> rides, DateTime now) => rides
    .where(
      (ride) => ride.status == CarTripStatus.inProgress || (ride.status == CarTripStatus.published && (isRunning(ride, now) || ride.departsAt.isAfter(now))),
    )
    .firstOrNull;

/// Days of a weekly trip are on the page of that trip. Only when they are running or over do they stand on their own.
({List<CarTrip> coming, List<CarTrip> finished}) groupRides(List<CarTrip> rides, DateTime now) {
  bool over(CarTrip ride) =>
      !isRunning(ride, now) && (ride.status == CarTripStatus.completed || (ride.status != CarTripStatus.draft && ride.arrivesAt.isBefore(now)));
  final open = rides.where((ride) => ride.status != CarTripStatus.cancelled).toList();
  return (
    coming: [
      for (final ride in open)
        if (!over(ride) && (ride.planId == null || isRunning(ride, now))) ride,
    ],
    finished: open.where(over).toList().reversed.toList(),
  );
}
