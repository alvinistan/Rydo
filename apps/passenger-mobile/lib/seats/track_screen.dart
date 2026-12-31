import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:share_plus/share_plus.dart';

const _muted = TextStyle(color: AppColors.muted);

/// A trip and what the live connection last said about it.
typedef LiveTrip = ({Tracking trip, TrackingNow now});

final liveTripProvider = StreamProvider.autoDispose.family<LiveTrip, String>((ref, booking) {
  ref.watch(sessionProvider.select((session) => session.value));
  return followLive<LiveTrip>(
    ref,
    read: () async {
      final trip = await ref.read(apiProvider).tracking.getTracking(id: booking);
      return (trip: trip, now: trip.now);
    },
    ticket: (live) => live.trip.ticket,
    change: (live, now) => (trip: live.trip, now: TrackingNow.fromJson(now)),
    over: (live) => live.now.state == TrackingNowState.ended,
  );
}, retry: (_, _) => null);

/// A booking of a van, or of seats in a shared car.
typedef Shared = ({String booking, bool car});

final tripShareProvider = FutureProvider.autoDispose.family<TripShare, Shared>((ref, one) {
  final api = ref.watch(apiProvider);
  return one.car ? api.carSharingTracking.getCarTripShare(id: one.booking) : api.tracking.getTripShare(id: one.booking);
}, retry: (_, _) => null);

/// Opens the choice of apps for sending a text. Tests put another one in its place.
final sendTextProvider = Provider<Future<void> Function(String)>((ref) => (text) => SharePlus.instance.share(ShareParams(text: text)));

/// Where the van is, and when it arrives.
class TrackScreen extends ConsumerWidget {
  const TrackScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final provider = liveTripProvider(booking.id);
    final live = ref.watch(provider);
    final state = live.value?.now.state;
    return StepScaffold(
      title: state == TrackingNowState.onTheRoad ? texts.trackTitle : texts.trackShow,
      subtitle: '${format.place(booking.from)} – ${format.place(booking.to)}',
      children: [
        Loaded(
          live,
          retry: () => ref.invalidate(provider),
          builder: (live) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: _trip(texts, format, live.trip, live.now),
          ),
        ),
        if (state != null && state != TrackingNowState.ended) ShareTrip(booking.id),
      ],
    );
  }

  List<Widget> _trip(Texts texts, Format format, Tracking trip, TrackingNow now) {
    if (now.state == TrackingNowState.ended) return [Text(texts.trackEnded)];
    final at = now.position;
    final arrives = now.arrivesAt;
    final late = now.lateMinutes ?? 0;
    return [
      RouteMap(
        stops: [for (final stop in trip.stops) MapStop(format.place(stop.place), stop.latitude.toDouble(), stop.longitude.toDouble())],
        at: at == null ? null : (latitude: at.latitude.toDouble(), longitude: at.longitude.toDouble()),
        label: texts.trackMap(format.place(trip.from), format.place(trip.to)),
      ),
      if (at != null) PlaceAge(at.at),
      if (now.state == TrackingNowState.waiting) Text('${format.dayTime(trip.departsAt)}. ${texts.trackWaiting}'),
      if (now.state == TrackingNowState.onTheRoad && at == null) Text(texts.trackNoPlace),
      if (arrives != null)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texts.trackArrives(format.place(trip.dropoff)), style: _muted),
                Text(format.time(arrives), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
              ],
            ),
            late > 0 ? Pill(texts.trackLate('$late'), AppColors.orangeText) : Pill(texts.trackOnTime, AppColors.greenText),
          ],
        ),
      Panel(
        children: [
          if (trip.driver case final driver?) Text(driver, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${trip.vehicle}, ${trip.registrationNumber}', style: _muted),
          Text(trip.company, style: _muted),
        ],
      ),
      Text(texts.trackEstimate, style: _muted),
    ];
  }
}

/// How old the last known place is.
class PlaceAge extends StatefulWidget {
  const PlaceAge(this.at, {super.key});

  final DateTime at;

  @override
  State<PlaceAge> createState() => _PlaceAgeState();
}

class _PlaceAgeState extends State<PlaceAge> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final age = DateTime.now().difference(widget.at);
    final seconds = age.isNegative ? 0 : age.inSeconds;
    final fresh = seconds < 60;
    return Row(
      spacing: 8,
      children: [
        Icon(Icons.circle, size: 10, color: fresh ? AppColors.green : AppColors.orange),
        Expanded(child: Text(fresh ? texts.trackSeconds('$seconds') : texts.trackMinutes('${seconds ~/ 60}'))),
      ],
    );
  }
}

/// A link with which family and friends see the van without an account.
class ShareTrip extends ConsumerStatefulWidget {
  const ShareTrip(this.booking, {super.key, this.car = false});

  final String booking;
  final bool car;

  @override
  ConsumerState<ShareTrip> createState() => _ShareTripState();
}

class _ShareTripState extends ConsumerState<ShareTrip> with Saving {
  Shared get _one => (booking: widget.booking, car: widget.car);

  @override
  get changes => tripShareProvider(_one);

  Future<TripShare> _open() {
    final api = ref.read(apiProvider);
    return widget.car ? api.carSharingTracking.startCarTripShare(id: widget.booking) : api.tracking.startTripShare(id: widget.booking);
  }

  Future<void> _stop() {
    final api = ref.read(apiProvider);
    return widget.car ? api.carSharingTracking.stopCarTripShare(id: widget.booking) : api.tracking.stopTripShare(id: widget.booking);
  }

  Future<void> _send() => run(() async {
    final link = (await _open()).link;
    if (link != null) await ref.read(sendTextProvider)(link);
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final shared = ref.watch(tripShareProvider(_one)).value?.link != null;
    return Panel(
      title: texts.shareFamily,
      children: [
        Text(widget.car ? texts.rideShareHelp : texts.shareTripHelp, style: _muted),
        FilledButton.icon(onPressed: busy ? null : _send, icon: const Icon(Icons.share), label: Text(texts.shareTripSend)),
        if (shared)
          OutlinedButton(
            onPressed: busy ? null : () => run(_stop),
            child: Text(texts.shareTripStop),
          ),
      ],
    );
  }
}

/// The way to the map, from a booking.
class FollowButton extends StatelessWidget {
  const FollowButton(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => context.push('/bookings/${booking.id}/track'),
    icon: const Icon(Icons.location_on_outlined),
    label: Text(Texts.of(context).trackShow),
  );
}
