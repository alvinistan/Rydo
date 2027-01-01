import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';
import 'draft.dart';
import 'parts.dart';
import 'words.dart';

/// Before the release there is only how many women and men travel, and from the boarding on the booking numbers.
String passengerName(CarTripPassenger person) => person.fullName ?? person.booking;

/// Who has paid for a seat. On the day of the trip the owner marks who gets on, starts and finishes.
class RidePeople extends ConsumerStatefulWidget {
  const RidePeople(this.ride, {super.key});

  final CarTrip ride;

  @override
  ConsumerState<RidePeople> createState() => _RidePeopleState();
}

class _RidePeopleState extends ConsumerState<RidePeople> with Saving {
  /// Bookings whose passengers did not come.
  final _absent = <String>{};

  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  CarSharingTripsClient get _trips => ref.read(apiProvider).carSharingTrips;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final ride = widget.ride;
    final provider = ridePeopleProvider(ride.id);
    final people = ref.watch(provider);
    final numbers = ref.watch(rideNumbersProvider(ride.id)).value;
    final running = isRunning(ride, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Panel(
          title: texts.ridePeople,
          children: [
            Text(texts.rideSold('${ride.bookedSeats}', '${ride.seats}'), style: const TextStyle(fontWeight: FontWeight.w600)),
            if (ride.heldSeats > 0) Note(texts.ridePaying('${ride.heldSeats}')),
            if (numbers != null && numbers.bookings > 0) PassengerNumbers(numbers),
            if (running)
              FilledButton.icon(
                onPressed: () => context.push('/share/trips/${ride.id}/scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(texts.boardScan),
              ),
            Loaded(
              people,
              retry: () => ref.invalidate(provider),
              explain: rideErrorText,
              builder: (people) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  if (people.isEmpty && numbers?.bookings == 0) Note(texts.ridePeopleNone),
                  for (final person in people) _person(texts, person, running),
                ],
              ),
            ),
          ],
        ),
        if (people.value case final people? when running || ride.status == CarTripStatus.published && ride.bookedSeats > 0) _run(texts, people),
        if (ride.completedAt case final end?)
          Panel(
            title: texts.rideDone,
            children: [
              Text(Format.of(context).dayTime(end)),
              OutlinedButton(onPressed: () => context.push('/share/earnings'), child: Text(texts.rideEarnTitle, textAlign: TextAlign.center)),
            ],
          ),
      ],
    );
  }

  Widget _person(Texts texts, CarTripPassenger person, bool running) {
    final format = Format.of(context);
    String stop(CarBookingStop stop) => '${format.place(stop.place)}, ${format.time(stop.at)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Line([texts.seatOne(person.seat), if (person.fullName != null) person.booking].join(', '), passengerName(person)),
        if (person.phone case final phone?) SelectableText(phone),
        if ((person.pickup, person.dropoff) case (final on?, final off?)) Note('${stop(on)} → ${stop(off)}'),
        if (running && person.presence == CarTripPassengerPresence.onBoard)
          TextButton(
            onPressed: busy ? null : () => run(() => ref.read(apiProvider).carSharingBookings.unboardCarPassengers(id: widget.ride.id, booking: person.bookingId)),
            child: Text(texts.rideUndo, textAlign: TextAlign.center),
          ),
        switch (person.presence) {
          CarTripPassengerPresence.expected when running => OutlinedButton(
            onPressed: busy ? null : () => run(() => ref.read(apiProvider).carSharingBookings.boardCarPassengers(id: widget.ride.id, booking: person.bookingId)),
            child: Text(texts.rideBoardWho(passengerName(person)), textAlign: TextAlign.center),
          ),
          CarTripPassengerPresence.expected => const SizedBox.shrink(),
          CarTripPassengerPresence.onBoard => _state(texts.boardAboard, AppColors.greenText),
          CarTripPassengerPresence.travelled => _state(texts.rideTravelled, AppColors.muted),
          CarTripPassengerPresence.absent => _state(texts.boardMissed, AppColors.danger),
        },
        if (widget.ride.status == CarTripStatus.published || widget.ride.status == CarTripStatus.inProgress)
          TextButton(
            onPressed: () => context.push('/share/messages/${person.bookingId}'),
            child: Text(texts.msgPassenger, semanticsLabel: '${texts.msgPassenger}, ${passengerName(person)}', textAlign: TextAlign.center),
          ),
        TextButton(
          onPressed: () => context.push('/share/report/${person.bookingId}'),
          child: Text(texts.safeReport, semanticsLabel: '${texts.safeReport}, ${passengerName(person)}', textAlign: TextAlign.center),
        ),
      ],
    );
  }

  Widget _state(String text, Color colour) => Align(alignment: AlignmentDirectional.centerStart, child: Pill(text, colour));

  Widget _run(Texts texts, List<CarTripPassenger> people) {
    final ride = widget.ride;
    final now = DateTime.now();
    if (ride.status != CarTripStatus.inProgress) {
      final early = ride.startsFrom.isAfter(now);
      return Panel(
        title: texts.rideRun,
        children: [
          Note(texts.rideRunHelp),
          if (early) Text(texts.goStartFrom(Format.of(context).dayTime(ride.startsFrom))),
          if (!early)
            FilledButton(
              onPressed: busy ? null : _start,
              child: Text(texts.goStart, textAlign: TextAlign.center),
            ),
        ],
      );
    }
    // One ticket is for all seats of a booking, so they come or stay away together.
    final missing = <String, List<String>>{};
    for (final person in people) {
      if (person.presence == CarTripPassengerPresence.expected) (missing[person.bookingId] ??= []).add(person.fullName ?? '${person.booking} (${person.seat})');
    }
    return Panel(
      title: texts.rideRun,
      children: [
        if (missing.isNotEmpty) ...[
          Text(texts.boardWho, style: const TextStyle(fontWeight: FontWeight.w600)),
          Note(texts.rideAbsentHelp),
        ],
        for (final MapEntry(key: booking, value: names) in missing.entries)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _absent.contains(booking),
            onChanged: (on) => setState(() => on! ? _absent.add(booking) : _absent.remove(booking)),
            title: Text(names.join(', ')),
          ),
        FilledButton(
          onPressed: busy || ride.departsAt.isAfter(now)
              ? null
              : () => _sure(
                  texts.goFinishSure,
                  () => _trips.completeCarTrip(id: ride.id, body: CarTripEnd(absent: [..._absent.where(missing.containsKey)])),
                ),
          child: Text(texts.goFinish, textAlign: TextAlign.center),
        ),
      ],
    );
  }

  /// Asks about the location first, where that has not happened yet.
  Future<void> _start() async {
    if (await ref.read(gpsProvider).allowed()) {
      if (mounted) await _sure(Texts.of(context).rideStartSure, () => _trips.startCarTrip(id: widget.ride.id));
    } else if (mounted) {
      await context.push('/share/trips/${widget.ride.id}/start');
    }
  }

  Future<void> _sure(String question, Future<Object?> Function() step) async {
    if (await isSure(context, question)) await run(step);
  }
}
