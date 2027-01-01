import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart' show Note;
import 'words.dart';

final _messagesProvider = FutureProvider.autoDispose.family<CarMessages, String>((ref, booking) async {
  final talk = await ref.watch(apiProvider).carSharingMessages.getCarMessages(id: booking);
  if (talk.open && ref.mounted) {
    final timer = Timer(const Duration(seconds: 5), ref.invalidateSelf);
    ref.onDispose(timer.cancel);
  }
  return talk;
}, retry: (_, _) => null);

/// The passenger and the owner of a paid booking call or write to each other, until the trip is over.
class ContactScreen extends ConsumerStatefulWidget {
  const ContactScreen(this.booking, {super.key, required this.owner});

  final String booking;
  final bool owner;

  @override
  ConsumerState<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends ConsumerState<ContactScreen> with Saving {
  final _text = TextEditingController();

  @override
  ProviderOrFamily get changes => _messagesProvider(widget.booking);

  @override
  String explain(Texts texts, Object error) => switch (errorCode(error)) {
    'MESSAGES_CLOSED' => texts.errorMsgClosed,
    'TOO_MANY_MESSAGES' => texts.errorMsgMany,
    _ => rideErrorText(texts, error),
  };

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final sent = await run(
      () => ref.read(apiProvider).carSharingMessages.sendCarMessage(id: widget.booking, body: CarMessageInput(text: _text.text.trim())),
    );
    if (sent) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final talk = ref.watch(_messagesProvider(widget.booking));
    return StepScaffold(
      title: widget.owner ? texts.msgPassenger : texts.msgOwner,
      subtitle: talk.value?.booking,
      footer: talk.value?.open ?? false
          ? [
              TextField(controller: _text, maxLength: 500, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: texts.msgText, counterText: '')),
              ListenableBuilder(
                listenable: _text,
                builder: (_, _) => FilledButton(onPressed: busy || _text.text.trim().isEmpty ? null : _send, child: Text(texts.helpSend)),
              ),
            ]
          : null,
      children: [
        Loaded(
          talk,
          retry: () => ref.invalidate(_messagesProvider(widget.booking)),
          explain: rideErrorText,
          builder: (talk) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Panel(
                title: talk.name ?? texts.ticketPassenger,
                children: [
                  if (talk.phone case final phone?)
                    FilledButton.icon(
                      onPressed: () => ref.read(callProvider)(phone),
                      icon: const Icon(Icons.phone),
                      label: Text(texts.msgCall(phone), textAlign: TextAlign.center),
                    ),
                  Note(texts.msgHelp),
                ],
              ),
              if (talk.messages.isEmpty) Note(texts.msgNone),
              for (final message in talk.messages)
                Align(
                  alignment: message.mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.85,
                    child: Card(
                      color: message.mine ? Color.alphaBlend(AppColors.blue.withValues(alpha: 0.1), Colors.white) : Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 4,
                          children: [
                            Text(
                              '${message.mine ? texts.helpYou : talk.name ?? texts.ticketPassenger}, ${format.dayTime(message.at)}',
                              style: const TextStyle(fontSize: 13, color: AppColors.muted),
                            ),
                            Text(message.text),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (!talk.open) Text(texts.errorMsgClosed),
            ],
          ),
        ),
      ],
    );
  }
}
