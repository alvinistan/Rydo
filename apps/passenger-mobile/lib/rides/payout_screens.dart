import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/refund_screens.dart' show MoneyStep;
import 'data.dart';
import 'parts.dart';
import 'words.dart';

String _day(Format format, String day) => format.day(DateTime.parse(day));

String _error(Texts texts, Object error) => errorCode(error) == 'PAYOUT_NOT_FOUND' ? texts.errorPayoutNone : rideErrorText(texts, error);

String waitsFor(Texts texts, TripEarningState state) => switch (state) {
  TripEarningState.tripNotFinished => texts.earnTripOpen,
  TripEarningState.moneyOnTheWay => texts.earnOnWay,
  TripEarningState.cashOpen => texts.earnCashOpen,
  TripEarningState.ready => texts.earnReady,
};

Pill _state(Texts texts, Payout payout) => switch (payout.state) {
  PayoutState.toApprove => Pill(texts.payToApprove, AppColors.orangeText),
  PayoutState.noAccount => Pill(texts.payNoAccount, AppColors.orangeText),
  PayoutState.ready => Pill(texts.earnReady, AppColors.blue),
  PayoutState.sent => Pill(texts.paySent, AppColors.blue),
  PayoutState.paid => Pill(texts.payDone, AppColors.greenText),
  PayoutState.returned => Pill(texts.payReturned, AppColors.danger),
  PayoutState.onHold => Pill(texts.payOnHold, AppColors.orangeText),
  PayoutState.nextTime => Pill(payout.amount == 0 ? texts.payNothing : texts.payNextTime, AppColors.muted),
};

/// What the next payout would be now, and where it goes.
class NextPayout extends ConsumerWidget {
  const NextPayout({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Loaded(
      ref.watch(carPayoutsProvider),
      retry: () => ref.invalidate(carPayoutsProvider),
      explain: _error,
      builder: (next) => Panel(
        title: texts.earnNext(_day(format, next.nextPayoutOn)),
        children: [
          Text(format.money(next.nextAmount), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (next.heldSince case final since?) Warning(texts.payHeldNote(format.day(Format.there(since)))),
          if (next.broughtForward != 0) Line(texts.earnBefore, format.money(next.broughtForward)),
          Note(texts.earnWaitingHelp),
          if ((next.bank, next.accountEndsWith) case (final bank?, final digits?))
            Text(texts.earnTo(bank, digits))
          else ...[
            Text(texts.earnNoBank, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600)),
            OutlinedButton(onPressed: () => context.push('/share/licence'), child: Text(texts.earnBankLink, textAlign: TextAlign.center)),
          ],
        ],
      ),
    );
  }
}

class PayoutsScreen extends ConsumerWidget {
  const PayoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final payouts = ref.watch(carPayoutsProvider).value?.payouts;
    return StepScaffold(
      title: texts.earnEarlier,
      children: [
        const NextPayout(),
        if (payouts != null && payouts.any((payout) => payout.state == PayoutState.returned))
          Text(texts.earnReturnedHelp, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
        if (payouts != null && payouts.isEmpty) Note(texts.earnNone),
        for (final payout in payouts ?? const <Payout>[])
          Panel(
            children: [
              Line(_day(format, payout.payoutOn), format.money(payout.amount), big: true),
              Align(alignment: AlignmentDirectional.centerStart, child: _state(texts, payout)),
              OutlinedButton(onPressed: () => context.push('/share/payouts/${payout.id}'), child: Text(texts.earnOpen)),
            ],
          ),
        OutlinedButton(onPressed: () => context.push('/share/licence'), child: Text(texts.earnBankChange, textAlign: TextAlign.center)),
      ],
    );
  }
}

/// One statement with its trips.
class PayoutScreen extends ConsumerWidget {
  const PayoutScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.earnStatement,
      children: [
        Loaded(
          ref.watch(carPayoutProvider(id)),
          retry: () => ref.invalidate(carPayoutProvider(id)),
          explain: _error,
          builder: (detail) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _sum(texts, format, detail.payout),
              if (detail.payout.state != PayoutState.nextTime) _way(texts, format, detail.payout),
              Heading(texts.earnTrips),
              for (final trip in detail.trips)
                Panel(
                  title: '${format.place(trip.from)} – ${format.place(trip.to)}',
                  children: [
                    Note('${format.dayTime(trip.departsAt)} · ${trip.registrationNumber}'),
                    Line(texts.earnPaid, format.money(trip.customers)),
                    Line(texts.earnCommission, format.money(-trip.commission)),
                    Line(texts.earnYouGet, format.money(trip.net), big: true),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sum(Texts texts, Format format, Payout payout) => Panel(
    title: texts.earnOf(_day(format, payout.payoutOn)),
    children: [
      Align(alignment: AlignmentDirectional.centerStart, child: _state(texts, payout)),
      Line(texts.earnPaid, format.money(payout.customers)),
      Line(texts.earnCommission, format.money(-payout.commission)),
      if (payout.broughtForward != 0) Line(texts.earnBefore, format.money(payout.broughtForward)),
      const Divider(),
      Line(texts.earnYouGet, format.money(payout.amount), big: true),
      if ((payout.bank, payout.accountEndsWith) case (final bank?, final digits?)) Text(texts.earnTo(bank, digits)),
      if (payout.reference case final reference?) Line(texts.earnReference, reference),
      if (payout.state == PayoutState.returned) Text(texts.earnReturnedHelp, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
    ],
  );

  /// How far the money is.
  Widget _way(Texts texts, Format format, Payout payout) {
    final paid = payout.state == PayoutState.paid;
    final paidAt = payout.paidAt;
    return Panel(
      children: [
        MoneyStep(true, texts.rideDone, null),
        MoneyStep(true, texts.earnCommission, format.money(payout.commission)),
        MoneyStep(paid || payout.state == PayoutState.sent, texts.refundSent, _day(format, payout.payoutOn)),
        MoneyStep(paid, texts.payDone, paidAt == null ? texts.refundDepends : format.dayTime(paidAt)),
      ],
    );
  }
}
