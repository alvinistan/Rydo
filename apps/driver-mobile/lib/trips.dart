import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'location.dart';

/// Null when this person does not drive for a company.
final driverTripsProvider = FutureProvider.autoDispose<List<DriverTrip>>((ref) async {
  ref.watch(sessionProvider.select((session) => session.value));
  // The company can change a trip at any time.
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  try {
    return await ref.watch(apiProvider).tripsOfADriver.listDriverTrips();
  } catch (e) {
    if (errorCode(e) == 'NOT_A_DRIVER') return const [];
    rethrow;
  }
}, retry: (_, _) => null);

final driverTripProvider = FutureProvider.autoDispose.family<DriverTrip, String>((ref, id) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).tripsOfADriver.getDriverTrip(id: id);
}, retry: (_, _) => null);

/// Before the release it is empty until the trip starts, and then it has seats and booking numbers only.
final driverPassengersProvider = FutureProvider.autoDispose.family<List<DriverPassenger>, String>((ref, id) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).bookings.listDriverPassengers(id: id);
}, retry: (_, _) => null);

/// How many women and men travel.
final driverNumbersProvider = FutureProvider.autoDispose.family<PassengerSummary, String>((ref, id) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).bookings.getDriverPassengerSummary(id: id);
}, retry: (_, _) => null);

/// The state of a trip in a word that a driver understands.
class TripState extends StatelessWidget {
  const TripState(this.trip, {super.key});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return switch (trip.status) {
      DriverTripStatus.inProgress => Pill(texts.goOnRoad, AppColors.blue),
      DriverTripStatus.completed => Pill(texts.goDone, AppColors.greenText),
      _ when trip.acknowledged => Pill(texts.goAccepted, AppColors.greenText),
      _ => Pill(texts.goNew, AppColors.orangeText),
    };
  }
}

/// On the home page: the trip on the road first, then the next ones, then those that are over.
class TripList extends ConsumerWidget {
  const TripList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // Goes on with a trip that was on the road when the app was closed.
    ref.watch(sharingProvider);
    return Loaded(
      ref.watch(driverTripsProvider),
      retry: () => ref.invalidate(driverTripsProvider),
      builder: (trips) {
        final open = [
          ...trips.where((trip) => trip.status == DriverTripStatus.inProgress),
          ...trips.where((trip) => trip.status == DriverTripStatus.published),
        ];
        final over = trips.reversed.where((trip) => trip.status == DriverTripStatus.completed).take(20).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Heading(texts.goTrips),
            if (open.isEmpty) Text(texts.goTripsNone, style: const TextStyle(color: AppColors.muted)),
            for (final trip in open) TripCard(trip),
            if (over.isNotEmpty) Heading(texts.goTripsPast),
            for (final trip in over) TripCard(trip),
          ],
        );
      },
    );
  }
}

class TripCard extends StatelessWidget {
  const TripCard(this.trip, {super.key});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/trips/${trip.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Align(alignment: AlignmentDirectional.centerStart, child: TripState(trip)),
            RouteLines(from: trip.from, leaves: trip.departsAt, to: trip.to, arrives: trip.arrivesAt),
            Text(
              '${trip.vehicle.registrationNumber} · ${Texts.of(context).goSold('${trip.bookedSeats}', '${trip.seats}')}',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}
