import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart';
import 'data.dart';
import 'draft.dart';
import 'parts.dart';
import 'price_screens.dart' show OffersToAnswer;
import 'words.dart';

class MyRidesScreen extends ConsumerWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return ShareScaffold(
      title: texts.rideMine,
      children: [
        if (ref.watch(carSharingOpenProvider).value == false) Warning(texts.rideClosedOwner),
        FilledButton.icon(onPressed: () => context.push('/share/trips/new'), icon: const Icon(Icons.add), label: Text(texts.rideNew)),
        const OffersToAnswer(),
        Loaded(ref.watch(ridesProvider), retry: () => ref.invalidate(ridesProvider), explain: rideErrorText, builder: (mine) => _list(context, texts, mine)),
      ],
    );
  }

  Widget _list(BuildContext context, Texts texts, ({List<CarTrip> rides, List<CarTripPlan> plans}) mine) {
    final (:coming, :finished) = groupRides(mine.rides, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (coming.isEmpty && finished.isEmpty && mine.plans.isEmpty) Note(texts.rideNone),
        if (coming.isNotEmpty) Heading(texts.tripComing),
        for (final ride in coming) RideCard(ride),
        if (mine.plans.isNotEmpty) Heading(texts.rideWeekly),
        for (final plan in mine.plans) _PlanCard(plan),
        if (finished.isNotEmpty) Heading(texts.tripFinished),
        for (final ride in finished) RideCard(ride, finished: true),
        OutlinedButton(onPressed: () => context.push('/share/reviews'), child: Text(texts.rateReviews, textAlign: TextAlign.center)),
        OutlinedButton(onPressed: () => context.push('/share/earnings'), child: Text(texts.rideEarnTitle, textAlign: TextAlign.center)),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.path, required this.title, required this.pill, required this.route, required this.children});

  final String path;
  final String title;
  final Widget pill;
  final String route;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(path),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), pill],
            ),
            Text(route),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class RideCard extends StatelessWidget {
  const RideCard(this.ride, {super.key, this.finished = false, this.more = const []});

  final CarTrip ride;
  final bool finished;
  final List<Widget> more;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return _Row(
      path: '/share/trips/${ride.id}',
      title: Format.of(context).dayTime(ride.departsAt),
      pill: RidePill(ride.status.value, weekly: ride.planId != null, finished: finished, offSale: ride.withdrawnReason != null),
      route: journeyText(context, ride.from, ride.to),
      children: [
        Note('${ride.vehicle}, ${texts.rideSold('${ride.bookedSeats}', '${ride.seats}')}'),
        ...more,
        if (ride.problem case final problem?) Warning(problemText(texts, problem.value)),
        if (isRunning(ride, DateTime.now()) && ride.arrivesAt.isBefore(DateTime.now())) Warning(texts.rideToFinish),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard(this.plan);

  final CarTripPlan plan;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final next = plan.days.where((day) => day.status == CarTripPlanDayStatus.published).firstOrNull;
    final problem = plan.days.map((day) => day.problem).nonNulls.firstOrNull;
    return _Row(
      path: '/share/weekly/${plan.id}',
      title: '${weekdaysText(context, plan.weekdays)}, ${plan.leaves}',
      pill: Pill(texts.rideWeeklyOne, AppColors.muted),
      route: planJourney(context, plan) ?? '',
      children: [
        if (next != null) Note('${texts.tripNext}: ${Format.of(context).day(DateTime.parse(next.date))}'),
        if (next == null && problem != null) Warning(problemText(texts, problem.value)),
      ],
    );
  }
}

/// "Colombo to Jaffna"
String? planJourney(BuildContext context, CarTripPlan plan) {
  PlaceName? place(String id) => plan.places.where((place) => place.id == id).firstOrNull;
  final from = place(plan.journey.fromId);
  final to = place(plan.journey.toId);
  return from == null || to == null ? null : journeyText(context, from, to);
}
