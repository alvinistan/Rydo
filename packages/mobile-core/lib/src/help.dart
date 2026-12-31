import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'format.dart';
import 'saving.dart';
import 'screens.dart';
import 'session.dart';
import 'theme.dart';

/// Opens the phone with a number. The person still presses the call button.
final callProvider = Provider<Future<void> Function(String number)>((_) => (number) => launchUrl(Uri(scheme: 'tel', path: number)));

final helpProvider = FutureProvider.autoDispose.family<List<HelpTicket>, HelpSide>(
  (ref, side) async => ref.watch(sessionProvider).value == true ? await ref.watch(apiProvider).help.listHelp(side: side) : const [],
  retry: (_, _) => null,
);

final helpTicketProvider = FutureProvider.autoDispose.family<HelpTicket, String>(
  (ref, id) => ref.watch(apiProvider).help.getHelp(id: id),
  retry: (_, _) => null,
);

String helpTopicName(Texts texts, HelpTopic topic) => switch (topic) {
  HelpTopic.emergency => texts.topicEmergency,
  HelpTopic.booking => texts.topicBooking,
  HelpTopic.payment => texts.topicPayment,
  HelpTopic.driverOrVan => texts.topicDriver,
  HelpTopic.lostItem => texts.topicLost,
  HelpTopic.other => texts.topicOther,
  HelpTopic.breakdown => texts.topicBreakdown,
  HelpTopic.late2 => texts.topicLate,
  HelpTopic.roadClosed => texts.topicRoad,
  HelpTopic.cannotDrive => texts.topicCannotDrive,
  HelpTopic.unsafeDriving => texts.safeUnsafe,
  HelpTopic.rude => texts.safeRude,
  HelpTopic.differentCar => texts.safeCar,
  HelpTopic.moreMoney => texts.safeMoney,
};

(String, Color) _state(Texts texts, HelpStatus status) => switch (status) {
  HelpStatus.open => (texts.helpWaiting, AppColors.orangeText),
  HelpStatus.answered => (texts.helpAnswered, AppColors.greenText),
  HelpStatus.closed => (texts.helpClosed, AppColors.muted),
};

/// The first tap shows the numbers, so that nobody calls the police by accident. Calling also alerts the team, and never waits for it.
class Emergency extends ConsumerStatefulWidget {
  const Emergency({super.key, this.booking, this.trip, this.carBooking, this.carTrip});

  final String? booking;
  final String? trip;

  /// The same for a shared car.
  final String? carBooking;
  final String? carTrip;

  @override
  ConsumerState<Emergency> createState() => _EmergencyState();
}

class _EmergencyState extends ConsumerState<Emergency> {
  bool _open = false;
  bool _sending = false;
  bool? _alerted;

  Future<void> _tell() async {
    if (_sending || ref.read(sessionProvider).value != true) return;
    final help = ref.read(apiProvider).help;
    setState(() => _sending = true);
    var alerted = false;
    // The connection may come back in a moment.
    for (var i = 0; i < 3 && !alerted; i++) {
      try {
        if (i > 0) await Future<void>.delayed(const Duration(seconds: 2));
        await help.reportEmergency(body: EmergencyInput(bookingId: widget.booking, tripId: widget.trip, carBookingId: widget.carBooking, carTripId: widget.carTrip));
        alerted = true;
      } catch (_) {}
    }
    if (!mounted) return;
    ref.invalidate(helpProvider);
    setState(() {
      _sending = false;
      _alerted = alerted;
    });
  }

  void _call(String number) {
    _tell();
    ref.read(callProvider)(number);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final red = FilledButton.styleFrom(backgroundColor: AppColors.danger);
    if (!_open) {
      return FilledButton(
        style: red.copyWith(minimumSize: const WidgetStatePropertyAll(Size(64, 140))),
        onPressed: () => setState(() => _open = true),
        child: Column(
          spacing: 8,
          children: [
            const Icon(Icons.warning_amber, size: 44),
            Text(texts.helpEmergency, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            Text(texts.helpEmergencyHelp, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return Panel(
      title: texts.helpEmergency,
      children: [
        FilledButton(style: red, onPressed: () => _call('119'), child: Text(texts.helpPolice, textAlign: TextAlign.center)),
        FilledButton(style: red, onPressed: () => _call('1990'), child: Text(texts.helpAmbulance, textAlign: TextAlign.center)),
        if (_alerted != true && ref.watch(sessionProvider).value == true)
          OutlinedButton(onPressed: _sending ? null : _tell, child: Text(texts.helpAlertOnly, textAlign: TextAlign.center)),
        if (_alerted case final alerted?)
          Semantics(
            liveRegion: true,
            child: Text(
              alerted ? texts.helpAlerted : texts.helpAlertFailed,
              style: TextStyle(fontWeight: FontWeight.w600, color: alerted ? AppColors.greenText : AppColors.danger),
            ),
          ),
        Text(texts.helpCallFirst, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

/// What the person asked before.
class HelpTickets extends ConsumerWidget {
  const HelpTickets(this.side, {super.key});

  final HelpSide side;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Loaded(
      ref.watch(helpProvider(side)),
      retry: () => ref.invalidate(helpProvider(side)),
      builder: (tickets) => tickets.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Heading(texts.helpYours),
                for (final ticket in tickets)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/help/${ticket.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            _TopicAndState(ticket),
                            if (ticket.messages.lastOrNull case final last?) Text(last.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                            Text('${ticket.reference}, ${format.dayTime(ticket.createdAt)}', style: const TextStyle(color: AppColors.muted)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _TopicAndState extends StatelessWidget {
  const _TopicAndState(this.ticket);

  final HelpTicket ticket;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final (state, colour) = _state(texts, ticket.status);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [Text(helpTopicName(texts, ticket.topic), style: const TextStyle(fontWeight: FontWeight.w600)), Pill(state, colour)],
    );
  }
}

/// One conversation with the team.
class HelpTicketScreen extends ConsumerStatefulWidget {
  const HelpTicketScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<HelpTicketScreen> createState() => _HelpTicketScreenState();
}

class _HelpTicketScreenState extends ConsumerState<HelpTicketScreen> with Saving {
  final _text = TextEditingController();

  @override
  ProviderOrFamily get changes => helpTicketProvider(widget.id);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final sent = await run(
      () => ref.read(apiProvider).help.writeHelpMessage(id: widget.id, body: HelpMessageInput(text: _text.text.trim())),
    );
    if (sent) _text.clear();
    ref.invalidate(helpProvider);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final ticket = ref.watch(helpTicketProvider(widget.id));
    final open = ticket.value != null && ticket.value!.status != HelpStatus.closed;
    return StepScaffold(
      title: texts.helpTitle,
      subtitle: ticket.value?.reference,
      footer: open
          ? [
              TextField(controller: _text, maxLength: 2000, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: texts.helpAnswer, counterText: '')),
              ListenableBuilder(
                listenable: _text,
                builder: (_, _) => FilledButton(onPressed: busy || _text.text.trim().isEmpty ? null : _send, child: Text(texts.helpSend)),
              ),
            ]
          : null,
      children: [
        Loaded(
          ticket,
          retry: () => ref.invalidate(helpTicketProvider(widget.id)),
          builder: (ticket) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              _TopicAndState(ticket),
              if (ticket.topic == HelpTopic.emergency && open)
                Text(texts.helpAlerted, style: const TextStyle(fontWeight: FontWeight.w600)),
              for (final message in ticket.messages)
                Align(
                  alignment: message.staff ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                  child: FractionallySizedBox(
                    widthFactor: 0.85,
                    child: Card(
                      color: message.staff ? Colors.white : Color.alphaBlend(AppColors.blue.withValues(alpha: 0.1), Colors.white),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 4,
                          children: [
                            Text(
                              '${message.staff ? texts.helpTeam : texts.helpYou}, ${format.dayTime(message.at)}',
                              style: const TextStyle(fontSize: 13, color: AppColors.muted),
                            ),
                            Text(message.text),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (!open) Text(texts.helpClosedHelp),
            ],
          ),
        ),
      ],
    );
  }
}
