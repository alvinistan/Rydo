import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'cash.dart' show amountOf;

final driverChargesProvider = FutureProvider.autoDispose.family<List<Charge>, String>((ref, trip) {
  // The passenger answers while the driver waits.
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(apiProvider).extraCharges.listDriverCharges(id: trip);
}, retry: (_, _) => null);

/// What the admin allows. Empty while extra charges are switched off.
final chargeLimitsProvider = FutureProvider.autoDispose.family<List<ChargeLimit>, String>(
  (ref, trip) async => (await ref.watch(apiProvider).extraCharges.getChargeSettings(id: trip)).kinds,
  retry: (_, _) => null,
);

/// The driver asks the group that hired the van. Nothing is payable before the passenger approves it.
class ExtraChargeScreen extends ConsumerStatefulWidget {
  const ExtraChargeScreen(this.trip, {super.key});

  final String trip;

  @override
  ConsumerState<ExtraChargeScreen> createState() => _ExtraChargeScreenState();
}

class _ExtraChargeScreenState extends ConsumerState<ExtraChargeScreen> with Saving {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  ChargeType? _type;

  @override
  get changes => driverChargesProvider(widget.trip);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  static ChargeType _typeOf(ChargeLimit limit) => ChargeType.fromJson(limit.type.toJson());

  Future<void> _send(num amount) async {
    final sent = await run(
      () => ref.read(apiProvider).extraCharges.askForDriverCharge(
        id: widget.trip,
        body: DriverChargeInput(type: DriverChargeInputType.fromJson(_type!.toJson()), note: _note.text.trim(), amount: amount),
      ),
    );
    if (sent) {
      _amount.clear();
      _note.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final charges = ref.watch(driverChargesProvider(widget.trip));
    final limits = ref.watch(chargeLimitsProvider(widget.trip));
    return StepScaffold(
      title: texts.extraTitle,
      footer: [
        ListenableBuilder(
          listenable: Listenable.merge([_amount, _note]),
          builder: (_, _) {
            final amount = amountOf(_amount.text);
            final most = limits.value?.where((limit) => _typeOf(limit) == _type).firstOrNull?.maximum;
            final ready = amount != null && amount >= 1 && most != null && amount <= most && _note.text.trim().isNotEmpty;
            return FilledButton(onPressed: busy || !ready ? null : () => _send(amount), child: Text(texts.extraSend));
          },
        ),
      ],
      children: [
        Loaded(
          charges,
          retry: () => ref.invalidate(changes),
          builder: (charges) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final charge in charges) _Asked(charge)],
          ),
        ),
        Heading(texts.extraWhat),
        RadioGroup<ChargeType>(
          groupValue: _type,
          onChanged: (type) => setState(() => _type = type),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final limit in limits.value ?? const <ChargeLimit>[])
                  RadioListTile<ChargeType>(
                    value: _typeOf(limit),
                    title: Text(texts.extraMost(chargeName(texts, _typeOf(limit)), Format.of(context).money(limit.maximum))),
                  ),
              ],
            ),
          ),
        ),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: texts.extraAmount),
        ),
        TextField(
          controller: _note,
          maxLength: 200,
          decoration: InputDecoration(labelText: texts.extraNote),
        ),
        Text(texts.extraMust, style: const TextStyle(color: AppColors.orangeText)),
      ],
    );
  }
}

class _Asked extends StatelessWidget {
  const _Asked(this.charge);

  final Charge charge;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(
      children: [
        Line(chargeName(texts, charge.type), Format.of(context).money(charge.amount), big: true),
        Text(charge.note, style: const TextStyle(color: AppColors.muted)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: switch (charge.status) {
            ChargeStatus.pendingApproval => Pill(texts.extraAsked, AppColors.orangeText),
            ChargeStatus.approved => Pill(texts.extraApproved, AppColors.orangeText),
            ChargeStatus.rejected => Pill(texts.extraRejected, AppColors.danger),
            ChargeStatus.withdrawn => Pill(texts.extraTakenBack, AppColors.muted),
            ChargeStatus.paid => Pill(texts.extraPaid, AppColors.greenText),
          },
        ),
      ],
    );
  }
}

/// On the page of a trip on the road, only when one group has the whole van and the admin allows extra charges.
class ExtraChargeButton extends ConsumerWidget {
  const ExtraChargeButton(this.trip, {super.key});

  final String trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(chargeLimitsProvider(trip)).value?.isNotEmpty ?? false
      ? OutlinedButton.icon(
          onPressed: () => context.push('/trips/$trip/extra-charge'),
          icon: const Icon(Icons.payments_outlined),
          label: Text(Texts.of(context).extraTitle),
        )
      : const SizedBox.shrink();
}
