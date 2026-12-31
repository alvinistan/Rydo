import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'errors.dart';
import 'language.dart';
import 'screens.dart';
import 'theme.dart';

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

/// Whether the location is shared, and the last one.
typedef Sharing = ({bool on, Fix? last});

/// Sends the location during a trip and at no other time. The server refuses it after the trip, and then it stops here too.
abstract class LocationSharing extends Notifier<Sharing> {
  /// The trip on the road, while somebody is logged in.
  ProviderListenable<String?> get onTheRoad;

  Future<LocationAnswer> send(String trip, LocationInput points);

  /// The server says that this trip is over.
  void ended(String trip) {}

  static const _most = 200;

  StreamSubscription<Fix>? _fixes;
  final _waiting = <({Fix fix, Duration at})>[];
  final _clock = clock.stopwatch()..start();
  var _next = Duration.zero;
  var _sending = false;

  @override
  Sharing build() {
    final trip = ref.watch(onTheRoad);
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
    if (!await ref.read(gpsProvider).allowed() || !ref.mounted || _fixes != null || ref.read(onTheRoad) != trip) return;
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
      final answer = await send(
        trip,
        LocationInput(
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
      if (ref.mounted && const {'TRIP_NOT_STARTED', 'TRIP_NOT_FOUND'}.contains(errorCode(e))) {
        _off();
        ended(trip);
      }
      _next = _clock.elapsed + const Duration(seconds: 10);
    } finally {
      _sending = false;
    }
  }

  /// After the driver was asked for the permission.
  void again() => ref.invalidateSelf();
}

/// Before the first trip: what the location is for. The trip can also start without it, because the passengers wait.
class LocationQuestion extends StatelessWidget {
  const LocationQuestion({super.key, required this.why, required this.start});

  final String why;

  /// Null while the trip is being started.
  final void Function({required bool ask})? start;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final start = this.start;
    return StepScaffold(
      title: texts.goStart,
      footer: [
        FilledButton(onPressed: start == null ? null : () => start(ask: true), child: Text(texts.gpsAllow, textAlign: TextAlign.center)),
        OutlinedButton(onPressed: start == null ? null : () => start(ask: false), child: Text(texts.gpsWithout, textAlign: TextAlign.center)),
      ],
      children: [
        const Icon(Icons.location_on, size: 72, color: AppColors.blue),
        Heading(texts.gpsTitle),
        Text(why),
        for (final line in [texts.gpsStarts, texts.gpsStops, texts.gpsNever])
          Row(
            spacing: 12,
            children: [const Icon(Icons.check, color: AppColors.greenText), Expanded(child: Text(line))],
          ),
      ],
    );
  }
}

/// Whether the passengers can see the vehicle, and the way to change it.
class LocationState extends ConsumerWidget {
  const LocationState(this.sharing, {super.key, required this.on, required this.off});

  final NotifierProvider<LocationSharing, Sharing> sharing;
  final String on;
  final String off;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sharing.select((sharing) => sharing.on))) {
      return Align(alignment: AlignmentDirectional.centerStart, child: Pill(on, AppColors.greenText));
    }
    return Panel(
      children: [
        Text(off),
        OutlinedButton.icon(
          onPressed: () async {
            await ref.read(gpsProvider).ask();
            if (context.mounted) ref.read(sharing.notifier).again();
          },
          icon: const Icon(Icons.my_location),
          label: Text(Texts.of(context).gpsTurnOn, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
