import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

const _muted = TextStyle(color: AppColors.muted);

final tripCashProvider = FutureProvider.autoDispose.family<TripCash, String>((ref, trip) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).cash.getDriverTripCash(id: trip);
}, retry: (_, _) => null);

/// On the page of a trip, only when a passenger pays the driver.
class CashCard extends ConsumerWidget {
  const CashCard(this.trip, {super.key});

  final String trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Loaded(
      ref.watch(tripCashProvider(trip)),
      retry: () => ref.invalidate(tripCashProvider(trip)),
      builder: (cash) => cash.passengers.isEmpty
          ? const SizedBox.shrink()
          : Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(texts.cashTitle),
                subtitle: Text('${texts.cashOpen}: ${format.money(cash.outstanding)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/trips/$trip/cash'),
              ),
            ),
    );
  }
}

/// Every passenger who pays the driver.
class CashScreen extends ConsumerWidget {
  const CashScreen(this.trip, {super.key});

  final String trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.cashTitle,
      children: [
        Loaded(
          ref.watch(tripCashProvider(trip)),
          retry: () => ref.invalidate(tripCashProvider(trip)),
          builder: (cash) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (!cash.mayCollect) Text(texts.cashLater, style: _muted),
              Panel(
                children: [
                  Line(texts.cashDue, format.money(cash.due)),
                  Line(texts.cashDone, format.money(cash.collected)),
                  Line(texts.cashOpen, format.money(cash.outstanding), big: true),
                ],
              ),
              for (final one in cash.passengers)
                Panel(
                  title: one.fullName ?? one.booking,
                  children: [
                    Text([if (one.seats.isNotEmpty) texts.seatOne(one.seats), one.booking].join(' · '), style: _muted),
                    Line(one.outstanding > 0 ? texts.cashOpen : texts.cashDone, format.money(one.outstanding > 0 ? one.outstanding : one.collected), big: true),
                    for (final taken in one.taken)
                      Text('${texts.cashReceipt(taken.reference)}: ${format.money(taken.amount)}, ${format.time(taken.at)}', style: _muted),
                    if (cash.mayCollect && one.outstanding > 0)
                      FilledButton(onPressed: () => context.push('/trips/$trip/cash/${one.booking}'), child: Text(texts.cashFrom)),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The driver writes down what a passenger has paid. It may be less than the fare.
class TakeCashScreen extends ConsumerWidget {
  const TakeCashScreen(this.trip, this.booking, {super.key});

  final String trip;
  final String booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cash = ref.watch(tripCashProvider(trip));
    final texts = Texts.of(context);
    final passenger = cash.value?.passengers.where((one) => one.booking == booking).firstOrNull;
    if (cash.value?.mayCollect == true && passenger != null && passenger.outstanding > 0) return _Take(trip, passenger);
    return StepScaffold(
      title: texts.cashFrom,
      children: [
        Loaded(
          cash,
          retry: () => ref.invalidate(tripCashProvider(trip)),
          builder: (cash) => Text(cash.mayCollect ? texts.cashDone : texts.cashLater),
        ),
      ],
    );
  }
}

/// An amount as people write it, such as "4,500" or "4500.50".
num? amountOf(String text) {
  final plain = text.replaceAll(RegExp(r'[,\s]'), '');
  return RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(plain) ? num.parse(plain) : null;
}

class _Take extends ConsumerStatefulWidget {
  const _Take(this.trip, this.passenger);

  final String trip;
  final CashPassenger passenger;

  @override
  ConsumerState<_Take> createState() => _TakeState();
}

class _TakeState extends ConsumerState<_Take> with Saving {
  // The full amount is the usual case.
  late final _field = TextEditingController(text: '${widget.passenger.outstanding}'.replaceFirst(RegExp(r'\.0+$'), ''));
  // A request that is sent again after a lost answer keeps its key, so that the cash counts once.
  String _key = newKey();

  @override
  get changes => tripCashProvider(widget.trip);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _save(num amount) async {
    final navigator = GoRouter.of(context);
    final done = await run(() async {
      try {
        await ref.read(apiProvider).cash.collectDriverCash(
          id: widget.trip,
          body: CashInput(id: _key, booking: widget.passenger.booking, amount: amount),
        );
      } catch (e) {
        if (errorCode(e) != null) _key = newKey();
        rethrow;
      }
    });
    if (done) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final passenger = widget.passenger;
    final amount = amountOf(_field.text);
    final tooMuch = amount != null && amount > passenger.outstanding;
    return StepScaffold(
      title: texts.cashFrom,
      subtitle: [if (passenger.seats.isNotEmpty) texts.seatOne(passenger.seats), passenger.fullName ?? passenger.booking].join(', '),
      footer: [
        FilledButton(
          onPressed: busy || amount == null || amount <= 0 || tooMuch ? null : () => _save(amount),
          child: Text(texts.cashGot(format.money(amount ?? 0))),
        ),
      ],
      children: [
        Text(texts.cashDue, style: _muted),
        Text(format.money(passenger.outstanding), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
        TextField(
          controller: _field,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: texts.cashField, errorText: tooMuch ? texts.errorCashMuch : null, errorMaxLines: 3),
          onChanged: (_) => setState(() => _key = newKey()),
        ),
        Panel(
          children: [
            Line(texts.cashFare, format.money(passenger.due)),
            if (passenger.collected > 0) Line(texts.cashDone, format.money(passenger.collected)),
            Line(texts.cashNow, format.money(amount ?? 0)),
            const Divider(height: 1),
            Line(texts.cashOpen, format.money(tooMuch ? 0 : passenger.outstanding - (amount ?? 0)), big: true),
          ],
        ),
        Text(texts.cashHelp, style: _muted),
      ],
    );
  }
}
