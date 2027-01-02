import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';

const _muted = TextStyle(color: AppColors.muted);

/// Shows what comes back before a paid booking is cancelled.
class CancelScreen extends ConsumerStatefulWidget {
  const CancelScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<CancelScreen> createState() => _CancelScreenState();
}

class _CancelScreenState extends ConsumerState<CancelScreen> {
  bool _busy = false;

  Future<void> _cancel(num refund) async {
    final id = widget.booking.id;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final texts = Texts.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).bookings.cancelBooking(id: id, body: BookingCancellationInput(refund: refund));
      router.go('/bookings/$id');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
    container
      ..invalidate(bookingProvider(id))
      ..invalidate(bookingsProvider)
      ..invalidate(ticketsProvider(id))
      ..invalidate(refundsProvider((booking: id, car: false)))
      ..invalidate(hireRequestsProvider);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final terms = booking.cancellation;
    final texts = Texts.of(context);
    if (booking.status == BookingStatus.cancelled) return CancelledScreen(booking);
    if (terms == null) {
      return StepScaffold(
        title: texts.bookedReference(booking.reference),
        footer: [FilledButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
        children: [Text(texts.errorCancelLate)],
      );
    }
    return CancelQuestion(
      reference: booking.reference,
      route: RouteLines.booking(booking),
      refund: terms.refund,
      fee: terms.fee,
      percent: terms.percent,
      until: terms.until,
      cash: booking.paymentMethod == BookingPaymentMethod.cash,
      onCancel: _busy ? null : () => _cancel(terms.refund),
      onKeep: _busy ? null : () => context.go('/bookings/${booking.id}'),
    );
  }
}

/// The same question for vans and for shared cars.
class CancelQuestion extends StatelessWidget {
  const CancelQuestion({
    super.key,
    required this.reference,
    required this.route,
    required this.refund,
    required this.fee,
    required this.percent,
    required this.until,
    this.cash = false,
    required this.onCancel,
    required this.onKeep,
  });

  final String reference;
  final Widget route;
  final num refund;
  final num fee;
  final num percent;
  final DateTime until;
  final bool cash;
  final VoidCallback? onCancel;
  final VoidCallback? onKeep;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.cancelTitle,
      subtitle: texts.bookedReference(reference),
      footer: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: onCancel,
          child: Text(
            cash
                ? texts.cashCancel
                : refund > 0
                ? texts.cancelDo(format.money(refund))
                : texts.cancelDoNone,
          ),
        ),
        OutlinedButton(onPressed: onKeep, child: Text(texts.cancelKeep)),
      ],
      children: [
        Panel(children: [route]),
        Panel(
          children: cash
              ? [Text(texts.cashNothing)]
              : [
                  Line(texts.movedPaid, format.money(refund + fee)),
                  Line(texts.movedFee, format.money(fee)),
                  const Divider(height: 1),
                  Line(texts.movedBack, format.money(refund), big: true),
                  Text(
                    [texts.cancelNow('$percent', format.dayTime(until)), if (refund > 0) texts.cancelBackTo].join(' '),
                    style: _muted,
                  ),
                ],
        ),
        Text(texts.cancelGone, style: _muted),
      ],
    );
  }
}

/// A booking that has ended, with the way of the money.
class CancelledScreen extends StatelessWidget {
  const CancelledScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [FilledButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
      children: [
        Heading(switch (booking) {
          Booking(move: BookingMove(answer: BookingMoveAnswer.refused)) => texts.movedRefused,
          Booking(replacedBy: BookingLink()) => texts.changeDone,
          Booking(ticketHold: TicketHold()) => texts.holdHeld,
          _ => texts.mineCancelled,
        }),
        Panel(children: [RouteLines.booking(booking)]),
        if (booking.replacedBy case final next?) ...[
          Text(texts.changeNew(next.reference)),
          OutlinedButton(onPressed: () => context.push('/bookings/${next.id}'), child: Text(texts.changeNewShow)),
        ] else if (booking.ticketHold case final ticket?)
          OutlinedButton(onPressed: () => context.push('/tokens/${ticket.token}'), child: Text(texts.holdShow)),
        Refunds(booking.id, none: booking.replacedBy == null && booking.ticketHold == null ? Text(texts.refundNone, style: _muted) : const SizedBox.shrink()),
      ],
    );
  }
}

/// Every refund of a booking.
class Refunds extends ConsumerWidget {
  const Refunds(this.booking, {this.car = false, this.none = const SizedBox.shrink(), super.key});

  final String booking;

  /// Whether it is a booking of a shared car.
  final bool car;
  final Widget none;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Loaded(
    ref.watch(refundsProvider((booking: booking, car: car))),
    retry: () => ref.invalidate(refundsProvider((booking: booking, car: car))),
    builder: (refunds) => refunds.isEmpty
        ? none
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [for (final refund in refunds) _RefundPanel(refund, car: car, only: refunds.length == 1)]),
  );
}

class _RefundPanel extends StatelessWidget {
  const _RefundPanel(this.refund, {required this.car, required this.only});

  final Refund refund;
  final bool car;
  final bool only;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final status = refund.status;
    final received = status == RefundStatus.succeeded;
    final sent = received || status == RefundStatus.sent;
    final approved = sent || status == RefundStatus.approved;
    final (sentAt, finishedAt) = (refund.sentAt, refund.finishedAt);
    final state = switch (status) {
      RefundStatus.approved || RefundStatus.sent => texts.refundOnWay,
      RefundStatus.succeeded => texts.refundBack,
      RefundStatus.rejected => texts.refundRefused,
      _ => texts.refundCheck,
    };
    final reason = switch (refund.reason) {
      RefundReason.moveRefused => texts.movedRefused,
      RefundReason.tripCancelled => car ? texts.refundOwner : texts.refundCompany,
      RefundReason.paidTwice => texts.refundTwice,
      RefundReason.paidTooLate => texts.refundLate,
      RefundReason.wrongAmount => texts.refundAmount,
      RefundReason.complaint => texts.refundComplaint,
      RefundReason.teamCancelled => texts.refundTeam,
      RefundReason.priceDifference => texts.refundDifference,
      RefundReason.tokenRefunded => texts.refundToken,
      _ => texts.refundCancelled,
    };
    return Panel(
      children: [
        Text(refund.extraCharge ? '$state · ${texts.refundExtra}' : state, style: _muted),
        Text(format.money(refund.amount), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        MoneyStep(true, reason, format.dayTime(refund.createdAt)),
        if (status != RefundStatus.rejected) ...[
          MoneyStep(approved, texts.refundApproved, approved ? null : texts.refundNotYet),
          MoneyStep(sent, texts.refundSent, sent && sentAt != null ? format.dayTime(sentAt) : texts.refundNotYet),
          MoneyStep(received, texts.refundReceived, received && finishedAt != null ? format.dayTime(finishedAt) : texts.refundDepends),
        ],
        // Of several refunds, or of a price difference, the rest is no fee.
        if (only && refund.paid != refund.amount && refund.reason != RefundReason.priceDifference) ...[
          const Divider(height: 1),
          Line(texts.movedPaid, format.money(refund.paid)),
          Line(texts.movedFee, format.money(refund.paid - refund.amount)),
        ],
        if (refund.test) Text(texts.refundTest, style: const TextStyle(color: AppColors.orangeText)),
      ],
    );
  }
}

/// One line of what has happened to some money.
class MoneyStep extends StatelessWidget {
  const MoneyStep(this.done, this.title, this.note, {super.key});

  final bool done;
  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Icon(done ? Icons.check_circle : Icons.circle_outlined, color: done ? AppColors.greenText : AppColors.muted),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: done ? null : AppColors.muted)),
            if (note case final note?) Text(note, style: _muted),
          ],
        ),
      ),
    ],
  );
}
