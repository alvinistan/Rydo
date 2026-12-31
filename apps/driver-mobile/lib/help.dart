import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

const _problems = [
  (HelpTopic.breakdown, Icons.car_crash_outlined),
  (HelpTopic.late2, Icons.schedule),
  (HelpTopic.roadClosed, Icons.remove_road),
  (HelpTopic.cannotDrive, Icons.event_busy),
  (HelpTopic.other, Icons.chat_outlined),
];

/// Everything a driver needs when something goes wrong on a trip.
class DriverHelpScreen extends StatelessWidget {
  const DriverHelpScreen(this.trip, {super.key});

  final String trip;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    Widget row(IconData icon, String name, VoidCallback onTap) => ListTile(
      leading: Icon(icon),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    return StepScaffold(
      title: texts.helpGet,
      children: [
        Emergency(trip: trip),
        Heading(texts.helpProblem),
        Text(texts.helpProblemHelp, style: const TextStyle(color: AppColors.muted)),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (topic, icon) in _problems)
                row(icon, helpTopicName(texts, topic), () => context.push('/trips/$trip/help/${topic.toJson()}')),
              row(Icons.person_off_outlined, texts.topicMissed, () => context.push('/trips/$trip/missed')),
            ],
          ),
        ),
        const HelpTickets(HelpSide.driver),
      ],
    );
  }
}

/// One tap is enough. Words are only needed for something that is not in the list.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen(this.trip, this.topic, {super.key});

  ReportProblemScreen.named(this.trip, String topic, {super.key})
    : topic = _problems.map((one) => one.$1).firstWhere((one) => one.toJson() == topic, orElse: () => HelpTopic.other);

  final String trip;
  final HelpTopic topic;

  @override
  ConsumerState<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> with Saving {
  final _text = TextEditingController();

  bool get _wordsNeeded => widget.topic == HelpTopic.other;

  @override
  ProviderOrFamily get changes => helpProvider;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    HelpTicket? ticket;
    final sent = await run(
      () async => ticket = await ref
          .read(apiProvider)
          .help
          .askForHelp(body: HelpInput(topic: widget.topic, tripId: widget.trip, text: text.isEmpty ? null : text)),
    );
    if (sent && mounted) context.pushReplacement('/help/${ticket!.id}');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: helpTopicName(texts, widget.topic),
      footer: [
        ListenableBuilder(
          listenable: _text,
          builder: (_, _) =>
              FilledButton(onPressed: busy || _wordsNeeded && _text.text.trim().isEmpty ? null : _send, child: Text(texts.helpSend)),
        ),
      ],
      children: [
        Text(texts.helpProblemHelp),
        TextField(
          controller: _text,
          maxLength: 2000,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(labelText: _wordsNeeded ? texts.helpText : texts.helpMore, alignLabelWithHint: true),
        ),
      ],
    );
  }
}
