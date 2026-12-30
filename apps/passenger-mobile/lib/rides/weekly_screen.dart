import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/parts.dart' show Heading;
import '../share/parts.dart';
import 'data.dart';
import 'form_screen.dart';
import 'my_rides_screen.dart' show planJourney;
import 'parts.dart';
import 'words.dart';

class WeeklyScreen extends ConsumerWidget {
  const WeeklyScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).rideWeeklyOne,
    children: [
      Loaded(ref.watch(planProvider(id)), retry: () => ref.invalidate(planProvider(id)), explain: rideErrorText, builder: _Weekly.new),
    ],
  );
}

class _Weekly extends ConsumerStatefulWidget {
  const _Weekly(this.plan);

  final CarTripPlan plan;

  @override
  ConsumerState<_Weekly> createState() => _WeeklyState();
}

class _WeeklyState extends ConsumerState<_Weekly> with Saving {
  bool _ended = false;

  // An ended plan cannot be loaded again. The list loads when it is shown.
  @override
  get changes => _ended ? ridesProvider : rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  Future<void> _end(String question) async {
    if (!await isSure(context, question)) return;
    final done = await run(() async {
      await ref.read(apiProvider).carSharingTrips.endCarTripPlan(id: widget.plan.id);
      _ended = true;
    });
    if (done && mounted) context.canPop() ? context.pop() : context.go('/share/trips');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final plan = widget.plan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (planJourney(context, plan) case final journey?) Heading(journey),
        Note('${weekdaysText(context, plan.weekdays)}, ${plan.leaves}\n${plan.vehicle}'),
        Panel(
          title: texts.serviceNextDays,
          children: [
            if (plan.days.isEmpty) Note(texts.serviceNoDays),
            for (final day in plan.days)
              InkWell(
                onTap: day.tripId == null ? null : () => context.push('/share/trips/${day.tripId}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(format.day(DateTime.parse(day.date)), style: const TextStyle(fontWeight: FontWeight.w600)),
                          RidePill(day.status?.value, weekly: true),
                        ],
                      ),
                      if (day.status == CarTripPlanDayStatus.published) Note(texts.rideSold('${day.bookedSeats ?? 0}', '${day.seats ?? 0}')),
                      if (day.problem case final problem?) Warning(problemText(texts, problem.value)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Panel(
          children: [
            Note(texts.serviceChangeNote),
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RideFormScreen(plan: plan))),
              child: Text(texts.rideEdit),
            ),
            OutlinedButton(onPressed: busy ? null : () => _end(texts.rideEndSure), child: Text(texts.rideEnd)),
          ],
        ),
      ],
    );
  }
}
