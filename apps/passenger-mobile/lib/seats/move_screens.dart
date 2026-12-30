import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart' show Loaded, Panel;
import 'data.dart';
import 'parts.dart';

const _muted = TextStyle(color: AppColors.muted);

/// Loads everything again that an answer changes, and sends the answer.
mixin _Answering<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;

  Booking get booking;

  Future<void> answer(Future<Object?> Function(MovingPassengersClient moves) send, {required String next}) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final texts = Texts.of(context);
    setState(() => busy = true);
    try {
      await send(ref.read(apiProvider).movingPassengers);
      router.go(next);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
    container
      ..invalidate(bookingProvider(booking.id))
      ..invalidate(bookingsProvider)
      ..invalidate(ticketsProvider(booking.id))
      ..invalidate(otherTripsProvider(booking.id));
    if (mounted) setState(() => busy = false);
  }
}

/// The time to answer is over, or the answer was given on another device.
class _Answered extends StatelessWidget {
  const _Answered(this.booking);

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [FilledButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
      children: [Text(texts.errorMoveAnswered)],
    );
  }
}

/// Another van: say yes, choose another trip, or refuse.
class MovedScreen extends ConsumerStatefulWidget {
  const MovedScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<MovedScreen> createState() => _MovedScreenState();
}

class _MovedScreenState extends ConsumerState<MovedScreen> with _Answering {
  @override
  Booking get booking => widget.booking;

  @override
  Widget build(BuildContext context) {
    final move = booking.move;
    if (move == null || move.answer != BookingMoveAnswer.waiting) return _Answered(booking);
    final texts = Texts.of(context);
    final format = Format.of(context);
    final path = '/bookings/${booking.id}';
    return StepScaffold(
      title: texts.movedTitle,
      subtitle: texts.bookedReference(booking.reference),
      footer: [
        FilledButton(
          onPressed: busy ? null : () => answer((moves) => moves.acceptMove(id: booking.id), next: '$path/tickets'),
          child: Text(texts.movedOk),
        ),
        if (move.mayChooseOther)
          OutlinedButton(onPressed: busy ? null : () => context.push('$path/move/other'), child: Text(texts.movedOther)),
        if (move.mayRefuse) TextButton(onPressed: busy ? null : () => context.push('$path/move/refuse'), child: Text(texts.movedNo)),
      ],
      children: [
        Heading(texts.movedTo(booking.company)),
        Text([texts.movedWhy(move.fromCompany), if (move.mayRefuse) texts.movedCanSay].join(' '), style: _muted),
        Panel(
          children: [
            RouteLines.booking(booking),
            Text(booking.vehicle, style: const TextStyle(fontWeight: FontWeight.w600)),
            if ((booking.registrationNumber, booking.driver) case (final plate?, final driver?)) Text(texts.bookedVan(plate, driver)),
          ],
        ),
        Panel(
          title: texts.movedChanges,
          children: [
            Line(texts.movedCompany, '${move.fromCompany} → ${booking.company}'),
            Line(texts.movedLeaves, '${format.dayTime(move.fromDepartsAt)} → ${format.dayTime(booking.departsAt)}'),
            Line(texts.movedSeats, '${move.fromSeats.join(', ')} → ${booking.passengers.map((person) => person.seat).join(', ')}'),
            Line(texts.movedPaid, format.money(booking.fare)),
            Line(texts.movedMore, format.money(0), big: true),
            Text(texts.movedProtected(booking.company), style: _muted),
          ],
        ),
        Text(
          '${texts.movedAnswerBy(format.dayTime(move.answerBy))} '
          '${move.withoutAnswer == BookingMoveWithoutAnswer.accept ? texts.movedSilent(booking.company) : texts.movedSilentRefund}',
          style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class OtherTripScreen extends ConsumerStatefulWidget {
  const OtherTripScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<OtherTripScreen> createState() => _OtherTripScreenState();
}

class _OtherTripScreenState extends ConsumerState<OtherTripScreen> with _Answering {
  String? _chosen;

  @override
  Booking get booking => widget.booking;

  @override
  Widget build(BuildContext context) {
    final move = booking.move;
    if (move == null || move.answer != BookingMoveAnswer.waiting || !move.mayChooseOther) return _Answered(booking);
    final texts = Texts.of(context);
    final format = Format.of(context);
    final provider = otherTripsProvider(booking.id);
    final trips = ref.watch(provider);
    final offered = trips.value ?? const <OtherTrip>[];
    final trip = offered.where((one) => one.tripId == _chosen).firstOrNull ?? offered.firstOrNull;
    return StepScaffold(
      title: texts.movedOther,
      footer: [
        if (trip != null)
          FilledButton(
            onPressed: busy
                ? null
                : () => answer(
                    (moves) => moves.takeOtherTrip(
                      id: booking.id,
                      body: OtherTripInput(tripId: trip.tripId),
                    ),
                    next: '/bookings/${booking.id}',
                  ),
            child: Text(texts.movedTake),
          ),
        if (move.mayRefuse)
          TextButton(onPressed: busy ? null : () => context.push('/bookings/${booking.id}/move/refuse'), child: Text(texts.movedNoTrip)),
      ],
      children: [
        Text(texts.movedOtherHelp, style: _muted),
        Loaded(
          trips,
          retry: () => ref.invalidate(provider),
          builder: (trips) => trips.isEmpty
              ? Text(texts.movedNone)
              : RadioGroup<String>(
                  groupValue: trip?.tripId,
                  onChanged: (id) => setState(() => _chosen = id),
                  child: Column(
                    children: [
                      for (final one in trips)
                        Card(
                          child: RadioListTile<String>(
                            value: one.tripId,
                            title: Text('${format.dayTime(one.departsAt)} – ${format.dayTime(one.arrivesAt)}'),
                            subtitle: Text('${one.company}, ${one.vehicle}\n${texts.movedFree('${one.freeSeats}')}'),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        Panel(children: [Line(texts.movedPaid, format.money(booking.fare)), Line(texts.movedMore, format.money(0), big: true)]),
      ],
    );
  }
}

class RefuseScreen extends ConsumerStatefulWidget {
  const RefuseScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<RefuseScreen> createState() => _RefuseScreenState();
}

class _RefuseScreenState extends ConsumerState<RefuseScreen> with _Answering {
  @override
  Booking get booking => widget.booking;

  @override
  Widget build(BuildContext context) {
    final move = booking.move;
    if (move == null || move.answer != BookingMoveAnswer.waiting || !move.mayRefuse) return _Answered(booking);
    final texts = Texts.of(context);
    final format = Format.of(context);
    final fee = booking.fare - move.refund;
    return StepScaffold(
      title: texts.movedNo,
      subtitle: texts.bookedReference(booking.reference),
      footer: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: busy ? null : () => answer((moves) => moves.refuseMove(id: booking.id), next: '/bookings/${booking.id}'),
          child: Text(texts.movedRefund(format.money(move.refund))),
        ),
        OutlinedButton(onPressed: busy ? null : () => context.pop(), child: Text(texts.movedGoBack)),
      ],
      children: [
        Heading(texts.movedSure),
        Panel(
          children: [
            Line(texts.movedPaid, format.money(booking.fare)),
            Line(texts.movedFee, format.money(fee)),
            const Divider(height: 1),
            Line(texts.movedBack, format.money(move.refund), big: true),
            if (fee == 0) Text(texts.movedNoFee, style: _muted),
          ],
        ),
        Text(texts.movedSeatGone, style: _muted),
      ],
    );
  }
}

/// A cancelled booking. After a refusal it shows what comes back.
class RefusedScreen extends StatelessWidget {
  const RefusedScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final move = booking.move;
    final refused = move != null && move.answer == BookingMoveAnswer.refused;
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [FilledButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
      children: [
        Heading(refused ? texts.movedRefused : texts.mineCancelled),
        if (refused)
          Panel(
            children: [
              Line(texts.movedPaid, format.money(booking.fare)),
              Line(texts.movedBack, format.money(move.refund), big: true),
              Text(texts.movedRefusedHelp, style: _muted),
            ],
          ),
      ],
    );
  }
}
