import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

const _bold = TextStyle(fontWeight: FontWeight.w600);

/// One large choice of several, with a mark that is not only a colour.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({super.key, required this.title, required this.detail, required this.chosen, required this.onTap});

  final String title;
  final String detail;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: chosen,
    inMutuallyExclusiveGroup: true,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: chosen ? AppColors.blue : AppColors.line, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Icon(chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: chosen ? AppColors.blue : AppColors.muted),
        title: Text(title, style: _bold),
        subtitle: Text(detail),
      ),
    ),
  );
}

/// The rule for the price and for cancelling, with the numbers of this trip.
class CancelTerms extends StatelessWidget {
  const CancelTerms(this.steps, {super.key});

  /// From early to late.
  final List<RefundStep> steps;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    String line(RefundStep step) => switch (step.hoursBefore) {
      0 => steps.length == 1 ? texts.refundStepAll('${step.percent}') : texts.refundStepLast('${step.percent}'),
      >= 48 && final hours when hours % 24 == 0 => texts.refundStepDays('${hours ~/ 24}', '${step.percent}'),
      final hours => texts.refundStepHours('$hours', '${step.percent}'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        for (final text in [...steps.map(line), texts.refundStepNone]) Text(text, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

/// Asks for a login where it is needed. The person comes back to the same place.
Future<bool> isLoggedIn(BuildContext context, WidgetRef ref) async {
  if (await ref.read(sessionProvider.future)) return true;
  if (!context.mounted) return false;
  await context.push('/login');
  return context.mounted && ref.read(sessionProvider).value == true;
}

/// Pages with own bookings. Someone who is not logged in finds the way to the login.
class MembersOnly extends ConsumerWidget {
  const MembersOnly({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).value ?? true) return child;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: FilledButton(onPressed: () => context.push('/login'), child: Text(Texts.of(context).signInOrRegister)),
      ),
    );
  }
}

/// A number that goes up and down with two buttons.
class Counter extends StatelessWidget {
  const Counter(this.icon, this.name, this.value, this.least, this.most, this.onChanged, {super.key});

  final IconData icon;
  final String name;
  final int value;
  final int least;
  final int most;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
    child: Row(
      spacing: 16,
      children: [
        Icon(icon, color: AppColors.muted),
        Expanded(child: Text(name)),
        IconButton(
          tooltip: '$name: ${value - 1}',
          onPressed: value > least ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Semantics(
          liveRegion: true,
          child: Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          tooltip: '$name: ${value + 1}',
          onPressed: value < most ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    ),
  );
}
