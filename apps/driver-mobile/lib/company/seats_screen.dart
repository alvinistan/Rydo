import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../trips.dart';
import 'data.dart';

const _muted = TextStyle(color: AppColors.muted);

/// On the page of a trip, for an owner who drives: which seats are for sale.
class TripSeatsButton extends ConsumerWidget {
  const TripSeatsButton(this.trip, {super.key});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(ownCompanyProvider).value?.vehicle(trip.vehicle.id) == null
      ? const SizedBox.shrink()
      : OutlinedButton.icon(
          onPressed: () => context.push('/company/trips/${trip.id}/seats'),
          icon: const Icon(Icons.airline_seat_recline_normal),
          label: Text(Texts.of(context).openSeatsTitle),
        );
}

/// Takes seats of one trip off sale or puts them back. Seats with a passenger stay as they are.
class TripSeatsScreen extends ConsumerStatefulWidget {
  const TripSeatsScreen(this.trip, {super.key});

  final String trip;

  @override
  ConsumerState<TripSeatsScreen> createState() => _TripSeatsScreenState();
}

class _TripSeatsScreenState extends ConsumerState<TripSeatsScreen> with Saving {
  /// Null until something was tapped.
  Set<String>? _closed;

  @override
  get changes => tripSeatsProvider(widget.trip);

  @override
  String explain(Texts texts, Object error) => companyError(texts, error);

  Future<void> _save(Set<String> closed) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final saved = Texts.of(context).saved;
    final done = await run(() => ref.read(apiProvider).trips.changeTripSeats(id: widget.trip, body: TripSeatsInput(closedSeats: [...closed])));
    container.invalidate(driverTripsProvider);
    if (!mounted) return;
    setState(() => _closed = null);
    if (done) messenger.showSnackBar(SnackBar(content: Text(saved)));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final value = ref.watch(tripSeatsProvider(widget.trip));
    final seats = value.value;
    if (seats == null) {
      return StepScaffold(
        title: texts.openSeatsTitle,
        children: [Loaded(value, explain: companyError, retry: () => ref.invalidate(tripSeatsProvider(widget.trip)), builder: (_) => const SizedBox.shrink())],
      );
    }
    bool changeable(TripSeat seat) => seat.state == TripSeatState.available || seat.state == TripSeatState.blocked;
    final before = {for (final seat in seats.places) if (seat.state == TripSeatState.blocked) seat.label};
    // Somebody may have booked a seat since it was tapped.
    final closed = {for (final seat in seats.places) if (changeable(seat) && (_closed ?? before).contains(seat.label)) seat.label};
    final open = seats.totalSeats - closed.length;
    return StepScaffold(
      title: texts.openSeatsTitle,
      footer: [
        if (seats.canChange)
          FilledButton(
            onPressed: busy || open == 0 || closed.length == before.length && closed.containsAll(before) ? null : () => _save(closed),
            child: Text(texts.openSeatsSave),
          ),
      ],
      children: [
        Panel(
          children: [
            Fact(texts.ownPassengerSeats, '${seats.totalSeats}'),
            Fact(texts.seatsAvailable, '$open'),
            Fact(texts.seatsUnavailable, '${closed.length}'),
            Fact(texts.seatsBooked, '${seats.booked}'),
            if (seats.held > 0) Fact(texts.seatsHeld, '${seats.held}'),
            Fact(texts.seatsLeft, '${open - seats.booked - seats.held}'),
          ],
        ),
        if (seats.canChange) Text(texts.openSeatsHelp, style: _muted) else Text(texts.errorSeatsFixed, style: _muted),
        if (seats.canChange && seats.booked + seats.held > 0) Text(texts.openSeatsBookedStay, style: _muted),
        SeatPlan(
          seats: [
            for (final seat in seats.places)
              changeable(seat)
                  ? TripSeat(
                      seatNo: seat.seatNo,
                      label: seat.label,
                      row: seat.row,
                      column: seat.column,
                      ladies: seat.ladies,
                      state: closed.contains(seat.label) ? TripSeatState.blocked : TripSeatState.available,
                    )
                  : seat,
          ],
          canPick: changeable,
          onPick: seats.canChange
              ? (seat) => setState(() => _closed = closed.contains(seat.label) ? closed.difference({seat.label}) : {...closed, seat.label})
              : null,
        ),
        if (open == 0) Text(texts.errorNoSeatsOpen, style: const TextStyle(color: AppColors.danger)),
      ],
    );
  }
}
