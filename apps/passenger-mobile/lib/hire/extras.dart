import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/parts.dart';
import '../seats/pay_screen.dart' show TestPayment;
import '../share/parts.dart' show Loaded, Panel;

String _kind(Texts texts, ChargeType type) => switch (type) {
  ChargeType.waiting => texts.extraWaitTime,
  ChargeType.extraStop => texts.extraStop,
  ChargeType.routeChange => texts.extraRoute,
  ChargeType.night => texts.extraNight,
  ChargeType.toll => texts.extraToll,
  ChargeType.parking => texts.extraParking,
  ChargeType.other => texts.extraOther,
};

Pill _state(Texts texts, ChargeStatus status) => switch (status) {
  ChargeStatus.pendingApproval => Pill(texts.extraWaiting, AppColors.orangeText),
  ChargeStatus.approved => Pill(texts.extraApproved, AppColors.orangeText),
  ChargeStatus.rejected => Pill(texts.extraRejected, AppColors.muted),
  ChargeStatus.withdrawn => Pill(texts.extraTakenBack, AppColors.muted),
  ChargeStatus.paid => Pill(texts.extraPaid, AppColors.greenText),
};

bool _open(Charge charge) => charge.status == ChargeStatus.pendingApproval || charge.status == ChargeStatus.approved;

/// The extra charges of a hired van. Shows nothing when there are none.
class Extras extends ConsumerWidget {
  const Extras(this.booking, {super.key, this.onlyOpen = false});

  final String booking;
  final bool onlyOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Loaded(
      ref.watch(chargesProvider(booking)),
      retry: () => ref.invalidate(chargesProvider(booking)),
      builder: (all) {
        final charges = onlyOpen ? all.where(_open).toList() : all;
        if (charges.isEmpty) return const SizedBox.shrink();
        return Panel(
          title: texts.extraMany,
          children: [
            for (final charge in charges) ...[
              Line(_kind(texts, charge.type), format.money(charge.amount)),
              Text(charge.note, style: const TextStyle(color: AppColors.muted)),
              Align(alignment: AlignmentDirectional.centerStart, child: _state(texts, charge.status)),
              if (_open(charge))
                FilledButton(
                  onPressed: () => context.push('/bookings/$booking/extras/${charge.id}'),
                  child: Text(charge.status == ChargeStatus.approved ? texts.minePay : texts.extraLook),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// One extra charge: approve it or not, and then pay it.
class ExtraScreen extends ConsumerStatefulWidget {
  const ExtraScreen(this.booking, this.chargeId, {super.key});

  final Booking booking;
  final String chargeId;

  @override
  ConsumerState<ExtraScreen> createState() => _ExtraScreenState();
}

class _ExtraScreenState extends ConsumerState<ExtraScreen> with Saving {
  Payment? _payment;
  String? _news;

  Booking get _booking => widget.booking;

  @override
  get changes => chargesProvider(_booking.id);

  Future<void> _decide({required bool agreed}) => run(() async {
    final charges = ref.read(apiProvider).extraCharges;
    await (agreed ? charges.approveCharge(id: widget.chargeId) : charges.rejectCharge(id: widget.chargeId));
  });

  Future<void> _start() async {
    final texts = Texts.of(context);
    Payment? payment;
    final started = await run(() async {
      payment = await ref.read(apiProvider).payments.startPayment(body: PaymentInput(bookingId: _booking.id, chargeId: widget.chargeId));
    });
    if (!started) return;
    // Only the test payment exists. The page of a payment company opens here once there is one.
    setState(() {
      _payment = payment!.test ? payment : null;
      _news = payment!.test ? null : texts.extraPayNotYet;
    });
  }

  Future<void> _finish(bool paid) async {
    final texts = Texts.of(context);
    Payment? payment;
    final done = await run(() async {
      payment = await ref.read(apiProvider).payments.finishTestPayment(id: _payment!.id, body: TestPaymentResult(paid: paid));
    });
    if (!done) return;
    setState(() {
      _payment = null;
      _news = switch (payment!.status) {
        PaymentStatus.success => null,
        PaymentStatus.failed => texts.payFailed,
        _ => texts.extraRefund,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Loaded(
      ref.watch(chargesProvider(_booking.id)),
      retry: () => ref.invalidate(chargesProvider(_booking.id)),
      builder: (charges) {
        final charge = charges.where((one) => one.id == widget.chargeId).firstOrNull;
        if (charge == null) return StepScaffold(title: texts.extraTitle, children: [Text(texts.extraGone)]);
        final earlier = charges
            .where((one) => one != charge && (one.status == ChargeStatus.approved || one.status == ChargeStatus.paid))
            .fold<num>(0, (sum, one) => sum + one.amount);
        return _screen(texts, charge, earlier);
      },
    );
  }

  Widget _screen(Texts texts, Charge charge, num earlier) {
    final format = Format.of(context);
    final amount = format.money(charge.amount);
    final waiting = charge.status == ChargeStatus.pendingApproval;
    final approved = charge.status == ChargeStatus.approved;
    return StepScaffold(
      title: texts.extraTitle,
      footer: [
        if (waiting) ...[
          Text(texts.extraRule, style: const TextStyle(color: AppColors.muted)),
          FilledButton(onPressed: busy ? null : () => _decide(agreed: true), child: Text(texts.extraApprove(amount))),
          OutlinedButton(onPressed: busy ? null : () => _decide(agreed: false), child: Text(texts.extraReject)),
        ],
        if (approved && _payment == null) FilledButton(onPressed: busy ? null : _start, child: Text(texts.payButton(amount))),
        TextButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle)),
      ],
      children: [
        if (_news case final news?)
          Semantics(liveRegion: true, child: Text(news, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600))),
        if (approved && _payment != null) TestPayment(busy: busy, onEnd: _finish),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(texts.extraAsks(_booking.company), style: const TextStyle(color: AppColors.muted)),
            Text(amount, style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w700)),
            Heading(_kind(texts, charge.type)),
            Text(charge.note),
            Semantics(liveRegion: true, child: _state(texts, charge.status)),
          ],
        ),
        Panel(children: [RouteLines.booking(_booking)]),
        Panel(
          children: [
            Line(texts.extraAgreed, format.money(_booking.fare)),
            if (earlier > 0) Line(texts.extraEarlier, format.money(earlier)),
            Line(texts.extraThis, amount),
            if (_open(charge) || charge.status == ChargeStatus.paid) ...[
              const Divider(height: 1),
              Line(texts.extraTotal, format.money(_booking.fare + earlier + charge.amount), big: true),
            ],
          ],
        ),
      ],
    );
  }
}
