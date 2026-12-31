import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'theme.dart';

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
