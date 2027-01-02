import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';
import 'parts.dart';
import 'search.dart';

/// Shows one own booking once it is loaded.
class BookingLoader extends ConsumerWidget {
  const BookingLoader(this.id, this.builder, {super.key});

  final String id;
  final Widget Function(Booking booking) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(bookingProvider(id));
    if (booking.value case final booking?) return builder(booking);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).mineTitle)),
      body: Center(child: Loaded(booking, retry: () => ref.invalidate(bookingProvider(id)), builder: builder)),
    );
  }
}

class PayScreen extends ConsumerStatefulWidget {
  const PayScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> with Saving {
  late final Timer _clock;
  // The notice is about being moved to another van, which happens only to single seats.
  late bool _accepted = _van;
  Payment? _payment;
  String? _news;
  bool _inCash = false;

  Booking get _booking => widget.booking;

  bool get _van => _booking.type == BookingType.wholeVehicle;

  bool get _cash => _inCash && _booking.cashPossible;

  Duration get _left {
    final until = _booking.status == BookingStatus.pendingPayment ? _booking.heldUntil : null;
    final left = until?.difference(DateTime.now()) ?? Duration.zero;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  get changes => bookingProvider(_booking.id);

  Future<void> _start() async {
    final texts = Texts.of(context);
    Payment? payment;
    final started = await run(() async {
      payment = await ref.read(apiProvider).payments.startPayment(
        body: PaymentInput(bookingId: _booking.id, transferNotice: _van ? null : transferNotice),
      );
    });
    if (!started) return;
    // Only the test payment exists. The page of a payment company opens here once there is one.
    setState(() {
      _payment = payment!.test ? payment : null;
      _news = payment!.test ? null : texts.payNotYet;
    });
  }

  Future<void> _payDriver() async {
    final done = await run(() async {
      await ref.read(apiProvider).cash.payDriver(id: _booking.id, body: CashAgreement(transferNotice: _van ? null : transferNotice));
      ref.invalidate(bookingsProvider);
      ref.invalidate(hireRequestsProvider);
    });
    if (done && mounted) context.go('/bookings/${_booking.id}');
  }

  Future<void> _finish({required bool paid}) async {
    final texts = Texts.of(context);
    Payment? payment;
    final done = await run(() async {
      payment = await ref.read(apiProvider).payments.finishTestPayment(id: _payment!.id, body: TestPaymentResult(paid: paid));
      ref.invalidate(bookingsProvider);
      ref.invalidate(hireRequestsProvider);
    });
    if (!done || !mounted) return;
    if (payment!.status == PaymentStatus.success) return context.go('/bookings/${_booking.id}');
    setState(() {
      _payment = null;
      _news = payment!.status == PaymentStatus.failed ? texts.payFailed : texts.payTooLate;
    });
  }

  Future<void> _giveUp() async {
    final done = await run(() async {
      await ref.read(apiProvider).bookings.cancelBooking(id: _booking.id);
      ref.invalidate(bookingsProvider);
      ref.invalidate(hireRequestsProvider);
    });
    if (done && mounted) context.go('/my-trips');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final left = _left;
    final news = _news == null
        ? null
        : Semantics(liveRegion: true, child: Text(_news!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)));
    if (_booking.status == BookingStatus.confirmed || _booking.status == BookingStatus.completed) {
      return StepScaffold(
        title: texts.mineConfirmed,
        footer: [FilledButton(onPressed: () => context.go('/bookings/${_booking.id}/tickets'), child: Text(texts.ticketShow))],
        children: [RouteLines.booking(_booking)],
      );
    }
    if (left == Duration.zero && !busy) return _over(texts, news);
    final seconds = left.inSeconds;
    final clock = '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
    final amount = format.money(_booking.fare);
    final due = format.money(_booking.due ?? _booking.fare);
    return StepScaffold(
      title: texts.payTitle,
      top: ColoredBox(
        color: const Color(0xFFFDF0D8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            _van ? texts.hireHeld(clock) : texts.payHeld(clock),
            style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      footer: [
        if (_cash && _payment == null)
          FilledButton(
            onPressed: _accepted && !busy ? _payDriver : null,
            child: Text(
              !_accepted
                  ? texts.cashTick
                  : _van
                  ? texts.cashBookVan
                  : texts.cashBook,
            ),
          )
        else if (_payment == null)
          FilledButton(onPressed: _accepted && !busy ? _start : null, child: Text(_accepted ? texts.payButton(due) : texts.payTick)),
        TextButton(onPressed: busy ? null : _giveUp, child: Text(_van ? texts.hireGiveUp : texts.payGiveUp)),
      ],
      children: [
        ?news,
        if (_payment != null)
          TestPayment(busy: busy, onEnd: (paid) => _finish(paid: paid)),
        Panel(children: [RouteLines.booking(_booking)]),
        Panel(
          children: [
            if (_van) ...[
              Line(texts.hireVan, texts.hirePeople('${_booking.passengerCount}')),
              Line(_booking.vehicle, _booking.company),
            ] else ...[
              Line(texts.payYourSeats, _booking.passengers.map((person) => person.seat).join(', ')),
              Line(texts.payLine('${_booking.passengers.length}', format.money(_booking.seatPrice ?? 0)), amount),
            ],
            const Divider(height: 1),
            if (_booking.credit case final credit?) Line(texts.changeCredit, format.money(credit)),
            Line(texts.payTotal, due, big: true),
            if (_booking.replaces != null) Text(texts.changeKeepOld, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (_booking.cashPossible) Text(texts.cashSame, style: const TextStyle(color: AppColors.muted)),
            Text(texts.payNoChange, style: const TextStyle(color: AppColors.muted)),
            if (!_cash) CancelTerms(_booking.refundSteps),
          ],
        ),
        if (_payment == null && _booking.cashPossible) ...[
          Heading(texts.cashHow),
          RadioGroup<bool>(
            groupValue: _cash,
            onChanged: (cash) => setState(() => _inCash = cash!),
            child: Column(
              children: [
                Card(
                  child: RadioListTile<bool>(value: false, title: Text(texts.cashOnline)),
                ),
                Card(
                  child: RadioListTile<bool>(value: true, title: Text(texts.cashDriver), subtitle: Text(texts.cashWhen(amount))),
                ),
              ],
            ),
          ),
        ],
        if (_payment == null && !_van) ...[
          DecoratedBox(
            decoration: BoxDecoration(color: AppColors.blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Heading(texts.noticeTitle),
                  Text(texts.noticeText),
                  Text(texts.noticeRight, style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          CheckboxListTile(
            value: _accepted,
            onChanged: (accepted) => setState(() => _accepted = accepted!),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(texts.noticeTick, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ],
    );
  }

  Widget _over(Texts texts, Widget? news) => StepScaffold(
    title: texts.payTitle,
    footer: [
      FilledButton(
        onPressed: () => context.go(_van ? '/my-trips' : address('/trips/${_booking.tripId}', {'people': '${_booking.passengers.length}'})),
        child: Text(_van ? texts.mineTitle : texts.payChooseAgain),
      ),
    ],
    children: [
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: Icon(Icons.schedule, size: 56, color: AppColors.orange),
      ),
      Heading(texts.payOver),
      news ?? Text(_van ? texts.hireOverHelp : texts.payOverHelp),
    ],
  );
}

/// While no payment company is connected, the passenger decides how the payment ends.
class TestPayment extends StatelessWidget {
  const TestPayment({super.key, required this.busy, required this.onEnd});

  final bool busy;
  final void Function(bool paid) onEnd;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(
      title: texts.payTestTitle,
      children: [
        Text(texts.payTestHelp),
        FilledButton(onPressed: busy ? null : () => onEnd(true), child: Text(texts.payTestGood)),
        OutlinedButton(onPressed: busy ? null : () => onEnd(false), child: Text(texts.payTestBad)),
      ],
    );
  }
}
