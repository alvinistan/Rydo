import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'cash.dart';
import 'trips.dart';

const _muted = TextStyle(color: AppColors.muted);
const _strong = TextStyle(fontWeight: FontWeight.w600);

/// Who is on board. Empty when the trip has no passengers.
final boardingProvider = FutureProvider.autoDispose.family<Boarding, String>((ref, trip) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).tickets.getDriverBoarding(id: trip);
}, retry: (_, _) => null);

bool _same(DriverPassenger passenger, BoardingSeat seat) => passenger.booking == seat.booking && passenger.seat == seat.seat;

/// The passengers of a trip by seat. On the road it is the boarding list: a tap says who is on board. The driver sees no prices.
class PassengersScreen extends ConsumerStatefulWidget {
  const PassengersScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<PassengersScreen> createState() => _PassengersState();
}

class _PassengersState extends ConsumerState<PassengersScreen> with Saving {
  @override
  get changes => boardingProvider(widget.id);

  Future<void> _tap(BoardingSeat seat) => run(() async {
    final tickets = ref.read(apiProvider).tickets;
    if (seat.boardedAt == null) {
      await tickets.boardTicket(
        id: widget.id,
        body: BoardingInput(ticket: seat.ticket, method: BoardingInputMethod.list),
      );
    } else {
      await tickets.undoBoarding(id: widget.id, ticket: seat.ticket);
    }
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final id = widget.id;
    final boarding = ref.watch(boardingProvider(id));
    final now = boarding.value;
    final open = now?.open ?? false;
    return StepScaffold(
      title: texts.goPassengers,
      top: open
          ? ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(
                      texts.boardCount('${now!.seats.where((seat) => seat.boardedAt != null).length}', '${now.seats.length}'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    FilledButton.icon(
                      onPressed: () => context.push('/trips/$id/scan'),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text(texts.boardScan),
                    ),
                  ],
                ),
              ),
            )
          : null,
      footer: open ? [OutlinedButton(onPressed: () => context.push('/trips/$id/missed'), child: Text(texts.boardSomeone))] : null,
      children: [
        Loaded(
          ref.watch(driverPassengersProvider(id)),
          retry: () => ref.invalidate(driverPassengersProvider(id)),
          builder: (passengers) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Loaded(
                ref.watch(driverNumbersProvider(id)),
                retry: () => ref.invalidate(driverNumbersProvider(id)),
                builder: (numbers) =>
                    numbers.bookings == 0 && passengers.isEmpty ? Text(texts.goNobody) : Panel(children: [PassengerNumbers(numbers)]),
              ),
              if (boarding.hasError && now == null)
                Loaded(boarding, retry: () => ref.invalidate(boardingProvider(id)), builder: (_) => const SizedBox.shrink()),
              if (now != null && !open && passengers.isNotEmpty && now.seats.every((seat) => seat.boardedAt == null && !seat.missed))
                Text(texts.boardLater, style: _muted),
              for (final one in passengers) _Passenger(one, now?.seats.where((seat) => _same(one, seat)).firstOrNull, open && !busy ? _tap : null, open),
            ],
          ),
        ),
      ],
    );
  }
}

class _Passenger extends StatelessWidget {
  const _Passenger(this.passenger, this.seat, this.tap, this.open);

  final DriverPassenger passenger;
  final BoardingSeat? seat;
  final void Function(BoardingSeat)? tap;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final seat = this.seat;
    final aboard = seat?.boardedAt != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: aboard ? const Color(0xFFE0F4EA) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: open,
            toggled: open ? aboard : null,
            child: InkWell(
              onTap: seat == null || tap == null ? null : () => tap!(seat),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Text(passenger.fullName ?? passenger.booking, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(
                      [
                        if (passenger.seat case final label?) texts.seatOne(label) else texts.goPassengersCount('${passenger.people}'),
                        if ((passenger.pickup, passenger.dropoff) case (final on?, final off?))
                          '${format.place(on.place)}, ${format.time(on.at)} – ${format.place(off.place)}',
                        if (passenger.fullName != null) passenger.booking,
                      ].join('\n'),
                      style: _muted,
                    ),
                    if (seat != null && seat.cash && !seat.missed) Text(texts.boardCash, style: _strong.copyWith(color: AppColors.orangeText)),
                    if (seat != null && (open || aboard || seat.missed))
                      aboard
                          ? Pill(texts.boardAboard, AppColors.greenText)
                          : seat.missed
                          ? Pill(texts.boardMissed, AppColors.danger)
                          : Pill(texts.boardWaiting, AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
          if (passenger.phone case final phone?)
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: SelectableText(phone, style: _strong)),
        ],
      ),
    );
  }
}

/// Checks one ticket after the other, with the camera or by its number.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ScanScreen> createState() => _ScanState();
}

class _ScanState extends ConsumerState<ScanScreen> with Saving {
  final _number = TextEditingController();
  bool _typing = false;
  BoardingAnswer? _answer;

  @override
  get changes => boardingProvider(widget.id);

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _check(String ticket, BoardingInputMethod method) async {
    // The camera sees the same code many times in a second.
    if (busy || _answer != null || ticket.trim().isEmpty || ticket.length > 200) return;
    BoardingAnswer? answer;
    await run(() async {
      answer = await ref.read(apiProvider).tickets.boardTicket(
        id: widget.id,
        body: BoardingInput(ticket: ticket, method: method),
      );
    });
    if (mounted && answer != null) setState(() => _answer = answer);
  }

  @override
  Widget build(BuildContext context) {
    if (_answer case final answer?) {
      final passengers = ref.watch(driverPassengersProvider(widget.id)).value ?? const [];
      return _Answer(answer, passengers.where((one) => answer.seat != null && _same(one, answer.seat!)).firstOrNull, () {
        _number.clear();
        setState(() => _answer = null);
      });
    }
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.boardScan,
      footer: [
        if (_typing) ...[
          FilledButton(
            onPressed: busy || _number.text.trim().isEmpty ? null : () => _check(_number.text, BoardingInputMethod.number),
            child: Text(texts.boardCheck),
          ),
          TextButton(onPressed: () => setState(() => _typing = false), child: Text(texts.boardScan)),
        ] else
          OutlinedButton(onPressed: () => setState(() => _typing = true), child: Text(texts.boardType)),
      ],
      children: [
        if (_typing)
          TextField(
            controller: _number,
            autofocus: true,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: texts.boardNumber, hintText: 'TK-'),
            onChanged: (_) => setState(() {}),
            onSubmitted: (text) => _check(text, BoardingInputMethod.number),
          )
        else ...[
          Text(texts.boardHold, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: MobileScanner(
                onDetect: (found) => _check(found.barcodes.firstOrNull?.rawValue ?? '', BoardingInputMethod.scan),
                errorBuilder: (_, _) => ColoredBox(
                  color: AppColors.navy,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(texts.boardCamera, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (busy) const LinearProgressIndicator(),
      ],
    );
  }
}

/// Green or red over the whole screen, so that it can be read at a glance.
class _Answer extends StatelessWidget {
  const _Answer(this.answer, this.passenger, this.next);

  final BoardingAnswer answer;
  final DriverPassenger? passenger;
  final VoidCallback next;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final seat = answer.seat;
    final good = answer.result == BoardingAnswerResult.boarded;
    final what = switch (answer.result) {
      BoardingAnswerResult.boarded => [
        '${texts.boardAboard}.',
        seat?.cash ?? false ? texts.boardCash : texts.boardPaid,
        if (passenger?.dropoff case final off?) texts.boardOff(format.place(off.place)),
      ].join('\n'),
      BoardingAnswerResult.alreadyBoarded => texts.boardUsed(seat?.boardedAt == null ? '' : format.time(seat!.boardedAt!)),
      BoardingAnswerResult.wrongTrip => texts.boardOther,
      BoardingAnswerResult.cancelled => texts.boardEnded,
      _ => texts.boardUnknown,
    };
    final label = seat?.seat;
    final colour = good ? AppColors.greenText : AppColors.danger;
    return Scaffold(
      backgroundColor: colour,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 16,
                    children: [
                      CircleAvatar(radius: 44, backgroundColor: Colors.white, child: Icon(good ? Icons.check : Icons.close, size: 52, color: colour)),
                      Text(
                        good ? [if (label != null) texts.seatOne(label), ?passenger?.fullName].join('\n') : texts.boardNo,
                        style: const TextStyle(color: Colors.white, fontSize: 34, height: 1.15, fontWeight: FontWeight.w800),
                      ),
                      Text(what, style: const TextStyle(color: Colors.white, fontSize: 18)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
                    onPressed: next,
                    child: Text(good ? texts.boardNext : texts.boardAgain),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colour,
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white),
                    ),
                    onPressed: () => context.pop(),
                    child: Text(texts.boardBack),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bookings of which nobody is on board. The driver says who did not come.
class MissedScreen extends ConsumerStatefulWidget {
  const MissedScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<MissedScreen> createState() => _MissedState();
}

class _MissedState extends ConsumerState<MissedScreen> with Saving {
  @override
  get changes => boardingProvider(widget.id);

  Future<void> _missed(String booking, String names) async {
    final texts = Texts.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${texts.boardMissed}: $names'),
        content: Text(texts.boardMissedHelp),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(texts.goNotYet)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(texts.boardMissed)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = GoRouter.of(context);
    final done = await run(() => ref.read(apiProvider).tickets.markDriverMissed(
      id: widget.id,
      body: MissedInput(booking: booking),
    ));
    container.invalidate(tripCashProvider(widget.id));
    if (done) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final passengers = ref.watch(driverPassengersProvider(widget.id)).value ?? const [];
    return StepScaffold(
      title: texts.boardWho,
      children: [
        Loaded(
          ref.watch(boardingProvider(widget.id)),
          retry: () => ref.invalidate(boardingProvider(widget.id)),
          builder: (boarding) {
            final here = {for (final seat in boarding.seats) if (seat.boardedAt != null || seat.missed) seat.booking};
            final absent = {for (final seat in boarding.seats) if (!here.contains(seat.booking)) seat.booking};
            if (!boarding.open) return Text(texts.boardLater);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (absent.isEmpty) Text(texts.boardNoneLeft),
                for (final booking in absent)
                  if (passengers.where((one) => one.booking == booking).toList() case final group when group.isNotEmpty)
                    Panel(
                      title: group.map((one) => one.fullName ?? booking).toSet().join(', '),
                      children: [
                        Text(
                          [
                            if (group.first.seat != null) texts.seatOne(group.map((one) => one.seat).join(', ')),
                            booking,
                          ].join('\n'),
                          style: _muted,
                        ),
                        OutlinedButton(
                          onPressed: busy ? null : () => _missed(booking, group.map((one) => one.fullName ?? booking).toSet().join(', ')),
                          child: Text(texts.boardMissed),
                        ),
                      ],
                    ),
              ],
            );
          },
        ),
      ],
    );
  }
}
