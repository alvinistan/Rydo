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
  const AccountScreen({super.key, this.help});

  final String? help;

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
          AsyncData(:final value) => _AccountForm(value, help),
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
  const _AccountForm(this.me, this.help);

  final String? help;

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
