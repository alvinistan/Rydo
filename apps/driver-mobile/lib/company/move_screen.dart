import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../trips.dart';
import 'data.dart';

const _muted = TextStyle(color: AppColors.muted);

/// Runs a trip with few bookings, or moves all its passengers to another van.
class MoveScreen extends ConsumerStatefulWidget {
  const MoveScreen(this.trip, {super.key});

  final String trip;

  @override
  ConsumerState<MoveScreen> createState() => _MoveScreenState();
}

class _MoveScreenState extends ConsumerState<MoveScreen> with Saving {
  String? _chosen;

  @override
  get changes => movePlanProvider(widget.trip);

  @override
  String explain(Texts texts, Object error) => companyError(texts, error);

  Future<void> _move(MoveTarget target) async {
    final texts = Texts.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(texts.moveTitle),
        content: Text(texts.companyMoveSure),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(texts.goNotYet)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(texts.yes)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await run(() => ref.read(apiProvider).movingPassengers.movePassengers(id: widget.trip, body: MoveInput(toTripId: target.tripId)));
    container
      ..invalidate(fewSeatsProvider)
      ..invalidate(driverTripsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final value = ref.watch(movePlanProvider(widget.trip));
    final plan = value.value;
    if (plan == null) {
      return StepScaffold(
        title: texts.moveTitle,
        children: [Loaded(value, explain: companyError, retry: () => ref.invalidate(movePlanProvider(widget.trip)), builder: (_) => const SizedBox.shrink())],
      );
    }
    final possible = [
      for (final target in plan.targets)
        if (target.possible) target,
    ];
    final target = plan.problem != null || plan.bookings.isEmpty
        ? null
        : possible.where((target) => target.tripId == _chosen).firstOrNull ?? possible.firstOrNull;
    final open = plan.bookings.isNotEmpty;
    return StepScaffold(
      title: format.dayTime(plan.departsAt),
      subtitle: texts.findTitle(format.place(plan.from), format.place(plan.to)),
      footer: [
        FilledButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          child: Text(open ? texts.moveRun : texts.ownBack),
        ),
        if (target != null) OutlinedButton(onPressed: busy ? null : () => _move(target), child: Text(texts.moveButton('${plan.passengers}'))),
      ],
      children: [
        if (plan.moved.isNotEmpty) _Answers(plan),
        if (plan.problem case final problem? when plan.moved.isEmpty)
          Text(switch (problem) {
            MovePlanProblem.off => texts.moveOff,
            MovePlanProblem.notOnSale => texts.moveNotOnSale,
            MovePlanProblem.noPassengers => texts.moveNobody,
            MovePlanProblem.tooLate => texts.moveTooLate,
            MovePlanProblem.noTrip => texts.moveNoTrip,
          }, style: const TextStyle(color: AppColors.orangeText)),
        if (open) ...[
          Heading(texts.companyFew('${plan.passengers}', '${plan.seats}')),
          Text('${plan.vehicle}. ${texts.companyNoMinimum}', style: _muted),
          Panel(
            children: [
              Line(texts.moveGetRuns, format.money(plan.earnsIfRuns), big: true),
              if (target != null) Line(texts.moveGetMoved, format.money(target.firstCompanyGets)),
            ],
          ),
        ],
        if (target != null) ...[
          Heading(texts.moveWhich),
          RadioGroup<String>(
            groupValue: target.tripId,
            onChanged: (id) => setState(() => _chosen = id),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final one in possible)
                    RadioListTile<String>(
                      value: one.tripId,
                      title: Text('${one.company}, ${one.vehicle}'),
                      subtitle: Text(texts.moveTarget(format.dayTime(one.departsAt), '${one.seats - one.freeSeats}', '${one.seats}', '${one.freeSeats}')),
                    ),
                ],
              ),
            ),
          ),
          for (final one in plan.targets)
            if (!one.possible) Text(texts.moveNotPossible(one.company, '${one.freeSeats}', '${plan.passengers}'), style: _muted),
          Panel(
            title: texts.moveWho,
            children: [
              for (final (index, booking) in plan.bookings.indexed)
                Line(_who(texts, booking.passenger, booking.reference), '${booking.seats} → ${target.newSeats.elementAtOrNull(index) ?? ''}'),
            ],
          ),
          Panel(
            title: texts.moveHappens,
            children: [
              Line(texts.moveUntil, format.dayTime(plan.until)),
              Line(texts.moveExtra, format.money(0)),
              Text(_rules(texts, format, plan.terms, target), style: _muted),
            ],
          ),
        ],
      ],
    );
  }

  static String _rules(Texts texts, Format format, MoveTerms terms, MoveTarget target) {
    final until = format.dayTime(target.departsAt.subtract(Duration(minutes: (terms.answerUntilHours * 60).round())));
    final choice = switch ((terms.mayRefuse, terms.mayChooseOther)) {
      (true, true) => texts.moveTellBoth(until),
      (true, false) => texts.moveTellRefuse(until),
      (false, true) => texts.moveTellOther(until),
      _ => null,
    };
    return [
      texts.moveTell,
      if (choice != null) ...[choice, terms.withoutAnswer == MoveTermsWithoutAnswer.accept ? texts.moveSilentTravel : texts.moveSilentRefund],
    ].join(' ');
  }
}

/// Neither is known before the passenger details are released.
String _who(Texts texts, String? passenger, String? reference) =>
    passenger == null && reference == null ? texts.privHidden : [?passenger, ?reference].join(', ');

class _Answers extends StatelessWidget {
  const _Answers(this.plan);

  final MovePlan plan;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final open = plan.moved.where((booking) => booking.answer == MovedBookingAnswer.waiting).length;
    return Panel(
      title: texts.moveAnswers,
      children: [
        Text([texts.moveDone, if (open > 0) texts.moveOpen('$open')].join(' '), style: const TextStyle(color: AppColors.greenText, fontWeight: FontWeight.w600)),
        for (final booking in plan.moved) ...[
          const Divider(height: 1),
          Text(_who(texts, booking.passenger, booking.reference), style: const TextStyle(fontWeight: FontWeight.w600)),
          if (booking.seats.isNotEmpty) Text(texts.moveCompanySeat(booking.company, booking.seats), style: _muted),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: switch (booking.answer) {
              MovedBookingAnswer.waiting => Pill(texts.moveCanRefuse(format.dayTime(booking.answerBy)), AppColors.orangeText),
              MovedBookingAnswer.accepted => Pill(texts.moveAccepted, AppColors.greenText),
              MovedBookingAnswer.otherTrip => Pill(texts.moveChoseOther, AppColors.greenText),
              MovedBookingAnswer.refused => Pill(texts.moveRefused, AppColors.danger),
              MovedBookingAnswer.none => Pill(texts.moveNoAnswer, AppColors.muted),
            },
          ),
        ],
        if (plan.problem == MovePlanProblem.notOnSale) Text(texts.moveClosed, style: _muted),
      ],
    );
  }
}
