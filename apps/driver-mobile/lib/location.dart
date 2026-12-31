import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'trips.dart';

/// The trip on the road, while somebody is logged in.
final _onTheRoadProvider = Provider.autoDispose<String?>((ref) {
  if (ref.watch(sessionProvider).value != true) return null;
  return ref.watch(
    driverTripsProvider.select((trips) => trips.value?.where((trip) => trip.status == DriverTripStatus.inProgress).firstOrNull?.id),
  );
});

final sharingProvider = NotifierProvider.autoDispose<LocationSharing, Sharing>(VanSharing.new);

class VanSharing extends LocationSharing {
  @override
  get onTheRoad => _onTheRoadProvider;

  @override
  Future<LocationAnswer> send(String trip, LocationInput points) => ref.read(apiProvider).tracking.sendLocation(id: trip, body: points);
}

/// On the road: the map with the own van, and whether the passengers can see it.
class OnTheWay extends ConsumerWidget {
  const OnTheWay(this.trip, {super.key});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final last = ref.watch(sharingProvider.select((sharing) => sharing.last));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        RouteMap(
          stops: [for (final stop in trip.stops) MapStop(format.place(stop.place), stop.latitude.toDouble(), stop.longitude.toDouble())],
          at: last == null ? null : (latitude: last.latitude, longitude: last.longitude),
          label: texts.trackMap(format.place(trip.from), format.place(trip.to)),
        ),
        LocationState(sharingProvider, on: texts.gpsOn, off: texts.gpsOff),
      ],
    );
  }
}
