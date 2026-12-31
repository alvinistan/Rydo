import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart' show bookingsProvider;
import '../seats/parts.dart' show MembersOnly;

const _topics = [HelpTopic.booking, HelpTopic.payment, HelpTopic.driverOrVan, HelpTopic.lostItem, HelpTopic.other];

final helpRoutes = [
  GoRoute(path: '/help', builder: (_, state) => HelpScreen(state.uri.queryParameters['booking'])),
  // Before the one with an id.
  GoRoute(
    path: '/help/new',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).helpTitle,
      child: AskHelpScreen(
        HelpTopic.values.where((topic) => topic.toJson() == state.uri.queryParameters['topic']).firstOrNull ?? HelpTopic.other,
        state.uri.queryParameters['booking'],
      ),
    ),
  ),
  GoRoute(
    path: '/help/:id',
    builder: (context, state) => MembersOnly(title: Texts.of(context).helpTitle, child: HelpTicketScreen(state.pathParameters['id']!)),
  ),
];

/// The numbers for an emergency are here also for somebody who is not logged in.
class HelpScreen extends ConsumerWidget {
  const HelpScreen(this.booking, {super.key});

  final String? booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.helpTitle,
      children: [
        Emergency(booking: booking),
        if (ref.watch(sessionProvider).value == false)
          OutlinedButton(onPressed: () => context.push('/login'), child: Text(texts.signInOrRegister))
        else ...[
          Heading(texts.helpAbout),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final topic in _topics)
                  ListTile(
                    title: Text(helpTopicName(texts, topic), style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(Uri(path: '/help/new', queryParameters: {'topic': topic.toJson(), 'booking': ?booking}).toString()),
                  ),
              ],
            ),
          ),
          const HelpTickets(HelpSide.passenger),
        ],
      ],
    );
  }
}

class AskHelpScreen extends ConsumerStatefulWidget {
  const AskHelpScreen(this.topic, this.booking, {super.key});

  final HelpTopic topic;
  final String? booking;

  @override
  ConsumerState<AskHelpScreen> createState() => _AskHelpScreenState();
}

class _AskHelpScreenState extends ConsumerState<AskHelpScreen> with Saving {
  final _text = TextEditingController();
  late String? _booking = widget.booking;

  @override
  ProviderOrFamily get changes => helpProvider;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    HelpTicket? ticket;
    final sent = await run(
      () async => ticket = await ref
          .read(apiProvider)
          .help
          .askForHelp(body: HelpInput(topic: widget.topic, bookingId: _booking, text: _text.text.trim())),
    );
    if (sent && mounted) context.pushReplacement('/help/${ticket!.id}');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final bookings = ref.watch(bookingsProvider).value ?? const [];
    return StepScaffold(
      title: helpTopicName(texts, widget.topic),
      footer: [
        ListenableBuilder(
          listenable: _text,
          builder: (_, _) => FilledButton(onPressed: busy || _text.text.trim().isEmpty ? null : _send, child: Text(texts.helpSend)),
        ),
      ],
      children: [
        if (bookings.isNotEmpty)
          DropdownButtonFormField<String?>(
            // The list arrives later than the first picture.
            key: ValueKey(bookings.length),
            isExpanded: true,
            initialValue: bookings.any((one) => one.id == _booking) ? _booking : null,
            decoration: InputDecoration(labelText: texts.helpWhichTrip),
            items: [
              DropdownMenuItem(child: Text(texts.helpNoTrip, overflow: TextOverflow.ellipsis)),
              for (final one in bookings)
                DropdownMenuItem(
                  value: one.id,
                  child: Text(
                    '${format.place(one.from)} – ${format.place(one.to)}, ${format.dayTime(one.departsAt)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (id) => setState(() => _booking = id),
          ),
        TextField(controller: _text, maxLength: 2000, minLines: 4, maxLines: 10, decoration: InputDecoration(labelText: texts.helpText, alignLabelWithHint: true)),
      ],
    );
  }
}
