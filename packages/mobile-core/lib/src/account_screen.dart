import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'errors.dart';
import 'language.dart';
import 'session.dart';

final meProvider = FutureProvider.autoDispose<Me>((ref) => ref.watch(apiProvider).myAccount.getMe(), retry: (_, _) => null);

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key, this.help, this.identityNumber = false});

  final String? help;
  final bool identityNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // The session can also end while this screen is open.
    ref.listen(sessionProvider, (_, session) {
      if (session.value == false) context.go('/');
    });
    return Scaffold(
      appBar: AppBar(title: Text(texts.account)),
      body: SafeArea(
        child: switch (ref.watch(meProvider)) {
          AsyncData(:final value) => _AccountForm(value, help, identityNumber: identityNumber),
          AsyncError(:final error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  Text(errorText(texts, error), textAlign: TextAlign.center),
                  OutlinedButton(onPressed: () => ref.invalidate(meProvider), child: Text(texts.tryAgain)),
                ],
              ),
            ),
          ),
          _ => Center(child: CircularProgressIndicator(semanticsLabel: texts.loading)),
        },
      ),
    );
  }
}

class _AccountForm extends ConsumerStatefulWidget {
  const _AccountForm(this.me, this.help, {required this.identityNumber});

  final String? help;
  final bool identityNumber;

  final Me me;

  @override
  ConsumerState<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<_AccountForm> {
  late final _name = TextEditingController(text: widget.me.fullName);
  late String _language = widget.me.locale;
  bool _busy = false;
  bool _nameMissing = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work, {String? done}) async {
    final messenger = ScaffoldMessenger.of(context);
    final texts = Texts.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      await work();
      message = done;
    } catch (e) {
      message = errorText(texts, e);
    }
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
    if (mounted) setState(() => _busy = false);
  }

  void _save() {
    final name = _name.text.trim();
    setState(() => _nameMissing = name.isEmpty);
    if (name.isEmpty) return;
    _run(
      () => ref.read(apiProvider).myAccount.updateMe(body: MeInput(fullName: name, locale: _language)),
      done: Texts.of(context).saved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(widget.me.phone ?? widget.me.email ?? '', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          maxLength: 100,
          autofillHints: const [AutofillHints.name],
          decoration: InputDecoration(labelText: texts.accountName, errorText: _nameMissing ? texts.errorName : null),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _language,
          decoration: InputDecoration(labelText: texts.accountLanguage),
          items: [
            for (final MapEntry(:key, :value) in languageNames.entries) DropdownMenuItem(value: key, child: Text(value)),
          ],
          onChanged: (code) => setState(() => _language = code!),
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _busy ? null : _save, child: Text(texts.save)),
        if (widget.identityNumber) _IdentityNumber(widget.me.nicEnding),
        const SizedBox(height: 12),
        if (widget.help case final help?) ...[
          OutlinedButton(onPressed: () => context.push(help), child: Text(texts.helpTitle)),
          const SizedBox(height: 12),
        ],
        OutlinedButton(
          onPressed: _busy ? null : () => _run(ref.read(sessionProvider.notifier).logOut),
          child: Text(texts.signOut),
        ),
      ],
    );
  }
}

/// Only the last characters ever come back from the server.
class _IdentityNumber extends ConsumerStatefulWidget {
  const _IdentityNumber(this.ending);

  final String? ending;

  @override
  ConsumerState<_IdentityNumber> createState() => _IdentityNumberState();
}

class _IdentityNumberState extends ConsumerState<_IdentityNumber> {
  late String? _ending = widget.ending;
  final _number = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _send(Future<Me> Function(MyAccountClient) change) async {
    final texts = Texts.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final me = await change(ref.read(apiProvider).myAccount);
      _ending = me.nicEnding;
      _number.clear();
    } catch (e) {
      _error = errorText(texts, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _save() {
    final number = _number.text.trim();
    if (number.isNotEmpty) _send((account) => account.saveMyNic(body: NicInput(nic: number)));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final ending = _ending;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(texts.nicNumber, style: Theme.of(context).textTheme.titleMedium),
          Text(texts.nicHelp),
          if (ending != null) ...[
            Semantics(liveRegion: true, child: Text(texts.nicSaved(ending), style: const TextStyle(fontWeight: FontWeight.w600))),
            if (_error case final error?) Text(error),
            OutlinedButton(onPressed: _busy ? null : () => _send((account) => account.removeMyNic()), child: Text(texts.nicRemove)),
          ] else ...[
            TextField(
              controller: _number,
              maxLength: 20,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: texts.nicNumber, errorText: _error, errorMaxLines: 3),
            ),
            OutlinedButton(onPressed: _busy ? null : _save, child: Text(texts.nicSave)),
          ],
        ],
      ),
    );
  }
}
