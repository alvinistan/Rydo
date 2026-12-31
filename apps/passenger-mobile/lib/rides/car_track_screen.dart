import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../seats/track_screen.dart' show PlaceAge, ShareTrip;
import 'car_location.dart';
import 'data.dart';
import 'parts.dart' show Note;
import 'words.dart';

typedef LiveCar = ({CarTracking trip, CarTrackingNow now});

/// A booked seat, or the own trip of an owner.
final liveCarProvider = StreamProvider.autoDispose.family<LiveCar, ({String id, bool owner})>((ref, one) {
  ref.watch(sessionProvider.select((session) => session.value));
  return followLive<LiveCar>(
    ref,
    read: () async {
      final tracking = ref.read(apiProvider).carSharingTracking;
      final trip = one.owner ? await tracking.getMyCarTracking(id: one.id) : await tracking.getCarTracking(id: one.id);
      return (trip: trip, now: trip.now);
    },
    ticket: (live) => live.trip.ticket,
    change: (live, now) => (trip: live.trip, now: CarTrackingNow.fromJson(now)),
    over: (live) => live.now.state == CarTrackingNowState.ended,
  );
}, retry: (_, _) => null);

RouteMap _map(Texts texts, Format format, CarTracking trip, MapPlace? at) => RouteMap(
  stops: [for (final stop in trip.stops) MapStop(format.place(stop.place), stop.latitude.toDouble(), stop.longitude.toDouble())],
  at: at,
  label: texts.trackMap(format.place(trip.from), format.place(trip.to)),
);

MapPlace? _place(TrackingPosition? at) => at == null ? null : (latitude: at.latitude.toDouble(), longitude: at.longitude.toDouble());

/// Where the car of an own booking is, and when it arrives.
class CarTrackScreen extends ConsumerWidget {
  const CarTrackScreen(this.booking, {super.key});

  final String booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final provider = liveCarProvider((id: booking, owner: false));
    final live = ref.watch(provider);
    final state = live.value?.now.state;
    final trip = live.value?.trip;
    return StepScaffold(
      title: state == CarTrackingNowState.onTheRoad ? texts.rideTrackTitle : texts.rideTrackShow,
      subtitle: trip == null ? null : '${format.place(trip.from)} – ${format.place(trip.to)}',
      children: [
        Loaded(
          live,
          retry: () => ref.invalidate(provider),
          explain: rideErrorText,
          builder: (live) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: _trip(texts, format, live.trip, live.now)),
        ),
        if (state != null && state != CarTrackingNowState.ended) ShareTrip(booking, car: true),
        if (state != null && state != CarTrackingNowState.ended)
          OutlinedButton(onPressed: () => context.push('/car-bookings/$booking/messages'), child: Text(texts.msgOwner, textAlign: TextAlign.center)),
        OutlinedButton(onPressed: () => context.push('/car-bookings/$booking/safety'), child: Text(texts.safeTitle)),
      ],
    );
  }

  List<Widget> _trip(Texts texts, Format format, CarTracking trip, CarTrackingNow now) {
    if (now.state == CarTrackingNowState.ended) return [Text(texts.trackEnded)];
    final arrives = now.arrivesAt;
    final late = now.lateMinutes ?? 0;
    return [
      _map(texts, format, trip, _place(now.position)),
      if (now.position case final at?) PlaceAge(at.at),
      if (now.state == CarTrackingNowState.waiting) Text('${format.dayTime(trip.departsAt)}. ${texts.rideTrackWaiting}'),
      if (now.state == CarTrackingNowState.onTheRoad && now.position == null) Text(texts.rideTrackNoPlace),
      if (arrives != null) ...[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Note(texts.trackArrives(format.place(trip.dropoff))),
            Text(format.time(arrives), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (now.kmLeft case final km?) Pill(texts.rideTrackLeft('$km'), AppColors.muted),
            late > 0 ? Pill(texts.trackLate('$late'), AppColors.orangeText) : Pill(texts.trackOnTime, AppColors.greenText),
          ],
        ),
      ],
      Panel(
        children: [
          Text(trip.driver, style: const TextStyle(fontWeight: FontWeight.w600)),
          Note('${trip.car}, ${trip.registrationNumber}'),
        ],
      ),
      Note(texts.rideTrackOnly),
    ];
  }
}

/// For the owner who drives: the own car, the next stop, and whether the passengers can see it.
class OnTheRoad extends ConsumerWidget {
  const OnTheRoad(this.ride, {super.key});

  final String ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final provider = liveCarProvider((id: ride, owner: true));
    final own = ref.watch(carSharingLocationProvider.select((sharing) => sharing.last));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          explain: rideErrorText,
          builder: (live) {
            final (:trip, :now) = live;
            final next = trip.stops.where((stop) => stop.place.id == now.nextStop?.id).firstOrNull ?? trip.stops.last;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _map(texts, format, trip, own == null ? _place(now.position) : (latitude: own.latitude, longitude: own.longitude)),
                Panel(
                  children: [
                    Line(texts.rideNextStop, format.place(next.place)),
                    if (now.kmLeft case final km?) Line(texts.rideKmLeft, texts.rideKm('$km')),
                    if (now.arrivesAt case final arrives?) Line(texts.rideArrives, format.time(arrives)),
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(
                        Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '${next.latitude},${next.longitude}'}),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.directions),
                      label: Text(texts.goDirections, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        LocationState(carSharingLocationProvider, on: texts.rideSeen, off: texts.rideGpsOff),
        Note(texts.rideOnlyDuring),
      ],
    );
  }
}

/// Starts the trip after the question about the location.
class StartRideScreen extends ConsumerStatefulWidget {
  const StartRideScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<StartRideScreen> createState() => _StartRideScreenState();
}

class _StartRideScreenState extends ConsumerState<StartRideScreen> with Saving {
  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  Future<void> _start({required bool ask}) async {
    final started = await run(() async {
      if (ask) await ref.read(gpsProvider).ask();
      await ref.read(apiProvider).carSharingTrips.startCarTrip(id: widget.id);
    });
    if (started && mounted) context.canPop() ? context.pop() : context.go('/share/trips/${widget.id}');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return LocationQuestion(why: '${texts.rideGpsWhy} ${texts.rideStartSure}', start: busy ? null : _start);
  }
}
