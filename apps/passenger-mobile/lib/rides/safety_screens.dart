import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart' show Note;

final _contactProvider = FutureProvider.autoDispose<EmergencyContact>(
  (ref) => ref.watch(apiProvider).carSharingSafety.getMyEmergencyContact(),
  retry: (_, _) => null,
);

final _blockedProvider = FutureProvider.autoDispose<List<BlockedPerson>>(
  (ref) => ref.watch(apiProvider).carSharingSafety.listBlockedPeople(),
  retry: (_, _) => null,
);

/// For a passenger with a booking, and for the owner with a trip.
class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key, this.booking, this.trip});

  final String? booking;
  final String? trip;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.safeTitle,
      children: [
        Emergency(carBooking: booking, carTrip: trip),
        const _Contact(),
        if (booking case final booking?) ...[
          OutlinedButton(onPressed: () => context.push('/car-bookings/$booking/track'), child: Text(texts.safeShare, textAlign: TextAlign.center)),
          TextButton(onPressed: () => context.push('/car-bookings/$booking/report'), child: Text(texts.safeReport, textAlign: TextAlign.center)),
        ],
        const _Blocked(),
      ],
    );
  }
}

class _Contact extends ConsumerWidget {
  const _Contact();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return Panel(
      title: texts.shareEmergency,
      children: [
        Note(texts.safeContactHelp),
        Loaded(
          ref.watch(_contactProvider),
          retry: () => ref.invalidate(_contactProvider),
          builder: (contact) => _ContactForm(contact.phone, key: ValueKey(contact.phone)),
        ),
      ],
    );
  }
}

class _ContactForm extends ConsumerStatefulWidget {
  const _ContactForm(this.saved, {super.key});

  final String? saved;

  @override
  ConsumerState<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends ConsumerState<_ContactForm> with Saving {
  late final _phone = TextEditingController(text: widget.saved);

  @override
  ProviderOrFamily get changes => _contactProvider;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.saved == null) Text(texts.safeContactNone),
        TextField(
          controller: _phone,
          maxLength: 20,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: texts.phoneNumber, counterText: ''),
        ),
        ListenableBuilder(
          listenable: _phone,
          builder: (_, _) {
            final phone = parseMobileNumber(_phone.text);
            return OutlinedButton(
              onPressed: busy || phone == null || phone == widget.saved
                  ? null
                  : () => run(() => ref.read(apiProvider).carSharingOwner.saveMyEmergencyContact(body: EmergencyContactInput(phone: phone))),
              child: Text(texts.save),
            );
          },
        ),
      ],
    );
  }
}

class _Blocked extends ConsumerStatefulWidget {
  const _Blocked();

  @override
  ConsumerState<_Blocked> createState() => _BlockedState();
}

class _BlockedState extends ConsumerState<_Blocked> with Saving {
  @override
  ProviderOrFamily get changes => _blockedProvider;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final people = ref.watch(_blockedProvider).value ?? const [];
    if (people.isEmpty) return const SizedBox.shrink();
    return Panel(
      title: texts.safeBlocked,
      children: [
        for (final person in people)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(person.name.isEmpty ? texts.rideSomebody : person.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              TextButton(
                onPressed: busy ? null : () => run(() => ref.read(apiProvider).carSharingSafety.unblockPerson(personId: person.id)),
                child: Text(texts.safeAllow, semanticsLabel: '${texts.safeAllow}, ${person.name.isEmpty ? texts.rideSomebody : person.name}'),
              ),
            ],
          ),
      ],
    );
  }
}

/// About the other person of a booking. An owner can only choose what fits a passenger.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen(this.booking, {super.key, required this.owner});

  final String booking;
  final bool owner;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> with Saving {
  final _text = TextEditingController();
  HelpTopic? _topic;
  bool _block = true;

  List<HelpTopic> get _topics => [
    if (!widget.owner) HelpTopic.unsafeDriving,
    HelpTopic.rude,
    if (!widget.owner) ...[HelpTopic.differentCar, HelpTopic.moreMoney],
    HelpTopic.other,
  ];

  @override
  ProviderOrFamily get changes => _blockedProvider;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _blockPerson() => ref.read(apiProvider).carSharingSafety.blockCarTraveller(id: widget.booking);

  Future<void> _send() async {
    HelpTicket? ticket;
    final text = _text.text.trim();
    final sent = await run(() async {
      // First, because it can be done twice without harm and a report cannot.
      if (_block) await _blockPerson();
      ticket = await ref
          .read(apiProvider)
          .help
          .askForHelp(body: HelpInput(topic: _topic!, carBookingId: widget.booking, text: text.isEmpty ? null : text));
    });
    if (sent && mounted) context.pushReplacement('/help/${ticket!.id}');
  }

  Future<void> _onlyBlock() async {
    if (await run(_blockPerson) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.safeReport,
      footer: [
        ListenableBuilder(
          listenable: _text,
          builder: (_, _) => FilledButton(
            onPressed: busy || _topic == null || (_topic == HelpTopic.other && _text.text.trim().isEmpty) ? null : _send,
            child: Text(texts.safeSend),
          ),
        ),
        TextButton(onPressed: busy ? null : _onlyBlock, child: Text(texts.safeOnlyBlock)),
      ],
      children: [
        Heading(texts.helpText),
        RadioGroup<HelpTopic>(
          groupValue: _topic,
          onChanged: (topic) => setState(() => _topic = topic),
          child: Column(
            children: [
              for (final topic in _topics) RadioListTile(contentPadding: EdgeInsets.zero, value: topic, title: Text(helpTopicName(texts, topic))),
            ],
          ),
        ),
        TextField(controller: _text, maxLength: 2000, minLines: 3, maxLines: 8, decoration: InputDecoration(labelText: texts.helpMore, alignLabelWithHint: true)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _block,
          onChanged: (on) => setState(() => _block = on!),
          title: Text(texts.safeBlock),
          subtitle: Note(texts.safeBlockPaid),
        ),
        Note('${texts.safeTeam} ${texts.safeSecret}'),
      ],
    );
  }
}
