import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'company/data.dart';

/// Null for a driver without an own company. Only the company sees money.
final earningsProvider = FutureProvider.autoDispose<CompanyEarnings?>((ref) async {
  ref.watch(sessionProvider.select((session) => session.value));
  // Appears as soon as the person has registered a company.
  ref.watch(ownCompanyProvider.select((own) => own.value?.company.id));
  try {
    return await ref.watch(apiProvider).payouts.getEarnings();
  } catch (e) {
    if (errorCode(e) == 'NO_COMPANY') return null;
    rethrow;
  }
}, retry: (_, _) => null);

final payoutProvider = FutureProvider.autoDispose.family<PayoutDetail, String>(
  (ref, id) => ref.watch(apiProvider).payouts.getMyPayout(id: id),
  retry: (_, _) => null,
);

String _day(Format format, String day) => format.day(DateTime.parse(day));

/// On the home page of an owner who drives.
class EarningsCard extends ConsumerWidget {
  const EarningsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earnings = ref.watch(earningsProvider).value;
    if (earnings == null) return const SizedBox.shrink();
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Panel(
        title: texts.earnTitle,
        children: [
          Line(texts.earnNext(_day(format, earnings.nextPayoutOn)), format.money(earnings.nextAmount), big: true),
          OutlinedButton(onPressed: () => context.push('/earnings'), child: Text(texts.earnTitle)),
        ],
      ),
    );
  }
}

class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.earnTitle,
      children: [
        Loaded(
          ref.watch(earningsProvider),
          retry: () => ref.invalidate(earningsProvider),
          builder: (earnings) => earnings == null
              ? Text(texts.earnNoneWaiting)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Text(texts.earnNext(_day(format, earnings.nextPayoutOn)), style: const TextStyle(color: AppColors.muted)),
                    Text(format.money(earnings.nextAmount), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                    if (earnings.broughtForward != 0) Line(texts.earnBefore, format.money(earnings.broughtForward)),
                    if ((earnings.bank, earnings.accountEndsWith) case (final bank?, final digits?))
                      Text(texts.earnTo(bank, digits))
                    else
                      Text(texts.earnNoBank, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600)),
                    Heading(texts.earnWaiting),
                    if (earnings.waiting.isEmpty)
                      Text(texts.earnNoneWaiting, style: const TextStyle(color: AppColors.muted))
                    else ...[
                      Text(texts.earnWaitingHelp, style: const TextStyle(color: AppColors.muted)),
                      for (final one in earnings.waiting)
                        _Trip(one.trip, more: '${texts.earnExpected}: ${_day(format, one.expectedOn)} · ${_waitsFor(texts, one.trip.state)}'),
                    ],
                    Heading(texts.earnEarlier),
                    if (earnings.payouts.isEmpty) Text(texts.earnNone, style: const TextStyle(color: AppColors.muted)),
                    for (final payout in earnings.payouts)
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push('/earnings/${payout.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 8,
                              children: [
                                Line(_day(format, payout.payoutOn), format.money(payout.amount), big: true),
                                Align(alignment: AlignmentDirectional.centerStart, child: _state(texts, payout)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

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
          ref.watch(payoutProvider(id)),
          retry: () => ref.invalidate(payoutProvider(id)),
          explain: (texts, error) => errorCode(error) == 'PAYOUT_NOT_FOUND' ? texts.errorPayoutNone : errorText(texts, error),
          builder: (detail) {
            final payout = detail.payout;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Panel(
                  title: texts.earnOf(_day(format, payout.payoutOn)),
                  children: [
                    Align(alignment: AlignmentDirectional.centerStart, child: _state(texts, payout)),
                    Line(texts.earnPaid, format.money(payout.customers)),
                    Line(texts.earnCommission, format.money(-payout.commission)),
                    if (payout.moved != 0) Line(texts.earnMoved, format.money(payout.moved)),
                    if (payout.cash != 0) Line(texts.earnCash, format.money(-payout.cash)),
                    if (payout.broughtForward != 0) Line(texts.earnBefore, format.money(payout.broughtForward)),
                    const Divider(),
                    Line(texts.earnYouGet, format.money(payout.amount), big: true),
                    if ((payout.bank, payout.accountEndsWith) case (final bank?, final digits?)) Text(texts.earnTo(bank, digits)),
                    if (payout.reference case final reference?) Line(texts.earnReference, reference),
                  ],
                ),
                Heading(texts.earnTrips),
                for (final trip in detail.trips) _Trip(trip),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Trip extends StatelessWidget {
  const _Trip(this.trip, {this.more});

  final TripEarning trip;
  final String? more;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Panel(
      title: '${format.place(trip.from)} – ${format.place(trip.to)}',
      children: [
        Text('${format.dayTime(trip.departsAt)} · ${trip.registrationNumber}', style: const TextStyle(color: AppColors.muted)),
        Line(texts.earnPaid, format.money(trip.customers)),
        Line(texts.earnCommission, format.money(-trip.commission)),
        if (trip.moved != 0) Line(texts.earnMoved, format.money(trip.moved)),
        if (trip.cash != 0) Line(texts.earnCash, format.money(-trip.cash)),
        Line(texts.earnYouGet, format.money(trip.net), big: true),
        if (more case final more?) Text(more, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

String _waitsFor(Texts texts, TripEarningState state) => switch (state) {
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
