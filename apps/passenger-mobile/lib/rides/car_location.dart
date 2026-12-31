import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

/// The shared trip that this person is driving now. Kept in the phone, so that most people, who never drive, cause no requests.
final drivingProvider = NotifierProvider<Driving, String?>(Driving.new);

class Driving extends Notifier<String?> {
  @override
  String? build() => ref.watch(sessionProvider).value == true ? ref.watch(preferencesProvider).getString(onTheRoadKey) : null;

  /// What the server says about own trips.
  void seen(Iterable<CarTrip> rides) {
    for (final ride in rides) {
      if (ride.status == CarTripStatus.inProgress) {
        if (state == null) _keep(ride.id);
      } else {
        ended(ride.id);
      }
    }
  }

  void ended(String trip) {
    if (state == trip) _keep(null);
  }

  void _keep(String? trip) {
    state = trip;
    final preferences = ref.read(preferencesProvider);
    unawaited(trip == null ? preferences.remove(onTheRoadKey) : preferences.setString(onTheRoadKey, trip));
  }
}

final carSharingLocationProvider = NotifierProvider<LocationSharing, Sharing>(CarSharingLocation.new);

class CarSharingLocation extends LocationSharing {
  @override
  get onTheRoad => drivingProvider;

  @override
  Future<LocationAnswer> send(String trip, LocationInput points) => ref.read(apiProvider).carSharingTracking.sendCarLocation(id: trip, body: points);

  @override
  void ended(String trip) => ref.read(drivingProvider.notifier).ended(trip);
}
