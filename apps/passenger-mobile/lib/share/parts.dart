import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

/// Shows the value once it is loaded. While it loads again, the old one stays, so that nothing typed is lost.
class Loaded<T> extends StatelessWidget {
  const Loaded(this.value, {super.key, required this.retry, required this.builder, this.explain = errorText});

  final AsyncValue<T> value;
  final VoidCallback retry;
  final Widget Function(T value) builder;
  final String Function(Texts texts, Object error) explain;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return switch (value) {
      AsyncValue(:final value?) => builder(value),
      AsyncError(:final error) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(explain(texts, error), textAlign: TextAlign.center),
            OutlinedButton(onPressed: retry, child: Text(texts.tryAgain)),
          ],
        ),
      ),
      _ => Center(child: CircularProgressIndicator(semanticsLabel: texts.loading)),
    };
  }
}

/// A screen of the registration. With [step], one of its four steps.
class ShareScaffold extends ConsumerWidget {
  const ShareScaffold({super.key, required this.title, this.step, required this.children});

  final String title;
  final int? step;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // The session can also end while this screen is open.
    ref.listen(sessionProvider, (_, session) {
      if (session.value == false) context.go('/');
    });
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        // Not a lazy list: a form that scrolls away must keep what was typed.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              if (step case final step?)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(texts.shareStep('$step'), style: const TextStyle(color: AppColors.muted)),
                    ExcludeSemantics(child: LinearProgressIndicator(value: step / 4, minHeight: 6, borderRadius: BorderRadius.circular(3))),
                  ],
                ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, this.title, this.state, required this.children});

  final String? title;
  final StateLabel? state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            if (title case final title?)
              if (state case final state?) StateRow(Text(title, style: titles), state) else Text(title, style: titles),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// What an admin wrote after a check.
class AdminMessage extends StatelessWidget {
  const AdminMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: AppColors.orange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(Texts.of(context).ownFromUs, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600)),
          Text(text, style: const TextStyle(color: AppColors.orangeText)),
        ],
      ),
    ),
  );
}

class Fact extends StatelessWidget {
  const Fact(this.name, this.value, {super.key});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(name, style: const TextStyle(color: AppColors.muted)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
}

class Entry extends StatelessWidget {
  const Entry(
    this.controller, {
    super.key,
    required this.label,
    required this.onChanged,
    this.error,
    this.maxLength = 100,
    this.keyboard,
    this.capitals = TextCapitalization.none,
    this.prefix,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final String? error;
  final int maxLength;
  final TextInputType? keyboard;
  final TextCapitalization capitals;
  final String? prefix;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    maxLength: maxLength,
    keyboardType: keyboard,
    textCapitalization: capitals,
    autocorrect: false,
    onChanged: (_) => onChanged(),
    decoration: InputDecoration(labelText: label, errorText: error, prefixText: prefix, counterText: ''),
  );
}

class Choice extends StatelessWidget {
  const Choice({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.error});

  final String label;
  final String? value;

  /// Value and name.
  final Map<String, String> options;
  final ValueChanged<String?>? onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, errorText: error),
    items: [
      for (final MapEntry(:key, :value) in options.entries) DropdownMenuItem(value: key, child: Text(value, overflow: TextOverflow.ellipsis)),
    ],
    onChanged: onChanged,
  );
}

/// The way to the next step. Back leads to the state of the registration, not through all steps.
class NextButton extends StatelessWidget {
  const NextButton(this.label, this.path, {super.key});

  final String label;
  final String path;

  @override
  Widget build(BuildContext context) => FilledButton(onPressed: () => context.pushReplacement(path), child: Text(label));
}
