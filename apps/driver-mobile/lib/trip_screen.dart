import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'cash.dart';
import 'trips.dart';

const _muted = TextStyle(color: AppColors.muted);

/// One trip of the driver: where it stops, who travels, and the button for the next step.
class TripScreen extends ConsumerWidget {
  const TripScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(driverTripProvider(id));
    if (trip.value case final trip?) return _Trip(trip);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).tripDetailsTitle)),
      body: Center(child: Loaded(trip, retry: () => ref.invalidate(driverTripProvider(id)), builder: (_) => const SizedBox.shrink())),
    );
  }
}

class _Trip extends ConsumerStatefulWidget {
  const _Trip(this.trip);

  final DriverTrip trip;

  @override
  ConsumerState<_Trip> createState() => _TripState();
}

class _TripState extends ConsumerState<_Trip> {
  bool _busy = false;

  Future<void> _do(Future<DriverTrip> Function({required String id}) step) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final texts = Texts.of(context);
    final id = widget.trip.id;
    setState(() => _busy = true);
    try {
      await step(id: id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
    container
      ..invalidate(driverTripsProvider)
      ..invalidate(driverPassengersProvider(id))
      ..invalidate(tripCashProvider(id))
      ..invalidate(driverTripProvider(id));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish() async {
    final texts = Texts.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(texts.goFinishSure),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(texts.goNotYet)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(texts.goFinishYes)),
        ],
      ),
    );
    if (sure == true && mounted) await _do(ref.read(apiProvider).tripsOfADriver.completeDriverTrip);
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final texts = Texts.of(context);
    final format = Format.of(context);
    final driving = ref.watch(apiProvider).tripsOfADriver;
    final now = DateTime.now();
    final waiting = trip.status == DriverTripStatus.published;
    final early = now.isBefore(trip.startsFrom);
    final passengers = ref.watch(driverPassengersProvider(trip.id));
    return StepScaffold(
      title: format.dayTime(trip.departsAt),
      subtitle: '${format.place(trip.from)} – ${format.place(trip.to)}',
      footer: [
        if (waiting && !trip.acknowledged) ...[
          Text(texts.goCannot, style: _muted),
          FilledButton(onPressed: _busy ? null : () => _do(driving.acknowledgeDriverTrip), child: Text(texts.goAccept)),
        ] else if (waiting) ...[
          if (early) Text(texts.goStartFrom(format.dayTime(trip.startsFrom)), style: _muted),
          FilledButton(onPressed: _busy || early ? null : () => _do(driving.startDriverTrip), child: Text(texts.goStart)),
        ] else if (trip.status == DriverTripStatus.inProgress)
          FilledButton(onPressed: _busy ? null : _finish, child: Text(texts.goFinish))
        else
          OutlinedButton(onPressed: () => context.go('/'), child: Text(texts.goTrips)),
      ],
      children: [
        if (trip.status == DriverTripStatus.completed)
          Panel(title: texts.goDone, children: [Text(texts.goDoneHelp)])
        else
          Align(alignment: AlignmentDirectional.centerStart, child: TripState(trip)),
        Panel(
          title: trip.vehicle.title,
          children: [
            Text('${trip.vehicle.registrationNumber} · ${texts.goSold('${trip.bookedSeats}', '${trip.seats}')}', style: _muted),
            Text(trip.company, style: _muted),
          ],
        ),
        Heading(texts.stopsTitle),
        Panel(
          children: [for (final stop in trip.stops) _Stop(stop, passengers.value)],
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: Text(texts.goPassengersCount('${_people(passengers.value ?? const [])}')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/trips/${trip.id}/passengers'),
          ),
        ),
        CashCard(trip.id),
      ],
    );
  }
}

int _people(Iterable<DriverPassenger> passengers) => passengers.fold(0, (sum, passenger) => sum + passenger.people);

class _Stop extends StatelessWidget {
  const _Stop(this.stop, this.passengers);

  final TripStop stop;
  final List<DriverPassenger>? passengers;

  bool _same(BookingStop other) => other.at == stop.at && other.place.id == stop.place.id;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final on = _people(passengers?.where((one) => _same(one.pickup)) ?? const []);
    final off = _people(passengers?.where((one) => _same(one.dropoff)) ?? const []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${format.place(stop.place)}, ${format.time(stop.at)}', style: const TextStyle(fontWeight: FontWeight.w600)),
        if (on > 0) Text(texts.goGetOn('$on'), style: _muted),
        if (off > 0) Text(texts.goGetOff('$off'), style: _muted),
      ],
    );
  }
}

/// Who travels, by seat. The driver sees no prices, only the cash to collect.
class PassengersScreen extends ConsumerWidget {
  const PassengersScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.goPassengers,
      children: [
        Loaded(
          ref.watch(driverPassengersProvider(id)),
          retry: () => ref.invalidate(driverPassengersProvider(id)),
          builder: (passengers) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (passengers.isEmpty) Text(texts.goNobody),
              for (final one in passengers)
                Panel(
                  title: one.fullName,
                  children: [
                    Text(
                      [
                        if (one.seat case final seat?) texts.seatOne(seat) else texts.goPassengersCount('${one.people}'),
                        '${format.place(one.pickup.place)}, ${format.time(one.pickup.at)} – ${format.place(one.dropoff.place)}',
                        one.booking,
                      ].join('\n'),
                      style: _muted,
                    ),
                    if (one.phone case final phone?) SelectableText(phone, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
