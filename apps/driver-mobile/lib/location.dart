import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'trips.dart';

typedef Fix = ({double latitude, double longitude, double accuracy});

/// The location of this phone. Tests put another one in its place.
class Gps {
  const Gps();

  static bool _granted(LocationPermission permission) =>
      permission == LocationPermission.always || permission == LocationPermission.whileInUse;

  Future<bool> allowed() async => await Geolocator.isLocationServiceEnabled() && _granted(await Geolocator.checkPermission());

  /// Asks the driver, or opens the settings where Android does not let the app ask again.
  Future<bool> ask() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return false;
    }
    if (!_granted(permission)) return false;
    if (await Geolocator.isLocationServiceEnabled()) return true;
    await Geolocator.openLocationSettings();
    return false;
  }

  /// Goes on while the phone is locked. Android shows the driver a notification all that time.
  Stream<Fix> fixes(Texts texts) => Geolocator.getPositionStream(
    locationSettings: AndroidSettings(
      accuracy: LocationAccuracy.high,
      intervalDuration: const Duration(seconds: 5),
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: texts.gpsOn,
        notificationText: texts.gpsStops,
        notificationChannelName: texts.gpsOn,
        notificationIcon: const AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
        enableWakeLock: true,
        setOngoing: true,
      ),
    ),
  ).map((fix) => (latitude: fix.latitude, longitude: fix.longitude, accuracy: fix.accuracy));
}

final gpsProvider = Provider<Gps>((ref) => const Gps());

/// The trip on the road, while somebody is logged in.
final _onTheRoadProvider = Provider.autoDispose<String?>((ref) {
  if (ref.watch(sessionProvider).value != true) return null;
  return ref.watch(
    driverTripsProvider.select((trips) => trips.value?.where((trip) => trip.status == DriverTripStatus.inProgress).firstOrNull?.id),
  );
});

/// Whether the location is shared, and the last one.
typedef Sharing = ({bool on, Fix? last});

/// Sends the location during a trip and at no other time. The server refuses it after the trip, and then it stops here too.
final sharingProvider = NotifierProvider.autoDispose<LocationSharing, Sharing>(LocationSharing.new);

class LocationSharing extends Notifier<Sharing> {
  static const _most = 200;

  StreamSubscription<Fix>? _fixes;
  final _waiting = <({Fix fix, Duration at})>[];
  final _clock = clock.stopwatch()..start();
  var _next = Duration.zero;
  var _sending = false;

  @override
  Sharing build() {
    final trip = ref.watch(_onTheRoadProvider);
    ref.onDispose(_stop);
    if (trip != null) unawaited(_begin(trip));
    return (on: false, last: null);
  }

  void _stop() {
    unawaited(_fixes?.cancel());
    _fixes = null;
    _waiting.clear();
  }

  Future<void> _begin(String trip) async {
    if (!await ref.read(gpsProvider).allowed() || !ref.mounted || _fixes != null || ref.read(_onTheRoadProvider) != trip) return;
    state = (on: true, last: null);
    _fixes = ref.read(gpsProvider).fixes(lookupTexts(ref.read(localeProvider))).listen(
      (fix) {
        state = (on: true, last: fix);
        _waiting.add((fix: fix, at: _clock.elapsed));
        if (_waiting.length > _most) _waiting.removeAt(0);
        if (_clock.elapsed >= _next) unawaited(_send(trip));
      },
      onError: (Object _) => _off(),
      onDone: _off,
    );
  }

  void _off() {
    _stop();
    if (ref.mounted) state = (on: false, last: null);
  }

  /// Without a connection the points wait here and are sent later with their age.
  Future<void> _send(String trip) async {
    if (_sending) return;
    _sending = true;
    final points = [..._waiting];
    try {
      final answer = await ref.read(apiProvider).tracking.sendLocation(
        id: trip,
        body: LocationInput(
          points: [
            for (final (:fix, :at) in points)
              LocationPoint(
                ageMs: (_clock.elapsed - at).inMilliseconds,
                latitude: fix.latitude,
                longitude: fix.longitude,
                accuracyM: fix.accuracy,
              ),
          ],
        ),
      );
      _waiting.removeWhere(points.contains);
      _next = _clock.elapsed + Duration(seconds: answer.nextInSeconds);
    } catch (e) {
      if (ref.mounted && const {'TRIP_NOT_STARTED', 'TRIP_NOT_FOUND'}.contains(errorCode(e))) _off();
      _next = _clock.elapsed + const Duration(seconds: 10);
    } finally {
      _sending = false;
    }
  }

  /// After the driver was asked for the permission.
  void again() => ref.invalidateSelf();
}

/// On the road: the map with the own van, and whether the passengers can see it.
class OnTheWay extends ConsumerWidget {
  const OnTheWay(this.trip, {super.key});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final sharing = ref.watch(sharingProvider);
    final last = sharing.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        RouteMap(
          stops: [for (final stop in trip.stops) MapStop(format.place(stop.place), stop.latitude.toDouble(), stop.longitude.toDouble())],
          at: last == null ? null : (latitude: last.latitude, longitude: last.longitude),
          label: texts.trackMap(format.place(trip.from), format.place(trip.to)),
        ),
        if (sharing.on)
          Align(alignment: AlignmentDirectional.centerStart, child: Pill(texts.gpsOn, AppColors.greenText))
        else
          Panel(
            children: [
              Text(texts.gpsOff),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(gpsProvider).ask();
                  if (context.mounted) ref.read(sharingProvider.notifier).again();
                },
                icon: const Icon(Icons.my_location),
                label: Text(texts.gpsTurnOn),
              ),
            ],
          ),
      ],
    );
  }
}
