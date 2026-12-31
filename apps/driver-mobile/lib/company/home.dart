import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';

/// On the home page of an owner: selling, and what needs an answer.
class OwnerCard extends ConsumerWidget {
  const OwnerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = ref.watch(ownCompanyProvider).value;
    if (own == null) return const SizedBox.shrink();
    final texts = Texts.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (own.maySell) ...[
            FilledButton.icon(onPressed: () => context.push('/company/sell'), icon: const Icon(Icons.add), label: Text(texts.companySell)),
            const _Waiting(),
            OutlinedButton(onPressed: () => context.push('/company/requests'), child: Text(texts.leadTitle)),
          ],
          OutlinedButton(onPressed: () => context.push('/company'), child: Text(texts.companySee)),
        ],
      ),
    );
  }
}

class _Waiting extends ConsumerWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    String route(PlaceName from, PlaceName to) => texts.findTitle(format.place(from), format.place(to));
    final leads = [
      for (final lead in ref.watch(hireLeadsProvider).value ?? const <HireRequest>[])
        if (lead.quotes.isEmpty) lead,
    ];
    return Column(
      spacing: 12,
      children: [
        for (final lead in leads)
          _Task(
            Icons.airport_shuttle_outlined,
            texts.companyNewHire,
            '${route(lead.from, lead.to)}. ${texts.leadAnswerBy(format.dayTime(lead.answersUntil))}',
            '/company/requests/${lead.id}',
          ),
        for (final plan in ref.watch(fewSeatsProvider).value ?? const <MovePlan>[])
          _Task(
            Icons.swap_horiz,
            texts.companyFew('${plan.passengers}', '${plan.seats}'),
            '${route(plan.from, plan.to)}, ${format.dayTime(plan.departsAt)}. ${texts.companyRunOrMove}',
            '/company/trips/${plan.tripId}/move',
          ),
      ],
    );
  }
}

class _Task extends StatelessWidget {
  const _Task(this.icon, this.title, this.detail, this.path);

  final IconData icon;
  final String title;
  final String detail;
  final String path;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: Icon(icon, color: AppColors.blue),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(path),
    ),
  );
}
