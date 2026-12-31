import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';


/// "Mon, Tue"
String weekdaysText(BuildContext context, Iterable<int> weekdays) => weekdays.map(Format.of(context).weekday).join(', ');

String journeyText(BuildContext context, PlaceName from, PlaceName to) {
  final format = Format.of(context);
  return Texts.of(context).findTitle(format.place(from), format.place(to));
}

class RidePill extends StatelessWidget {
  const RidePill(this.status, {super.key, this.weekly = false, this.finished = false, this.offSale = false});

  /// Such as "DRAFT". Null for a day of a weekly trip that has no trip.
  final String? status;
  final bool weekly;
  final bool finished;

  /// The team has stopped new bookings.
  final bool offSale;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    if (finished) return Pill(texts.tripFinished, AppColors.muted);
    return switch (status) {
      'DRAFT' => Pill(texts.tripDraft, AppColors.orangeText),
      'CANCELLED' => Pill(weekly ? texts.rideSkipped : texts.tripCancelled, AppColors.danger),
      'IN_PROGRESS' => Pill(texts.tripOnRoad, AppColors.greenText),
      'COMPLETED' => Pill(texts.tripFinished, AppColors.muted),
      'PUBLISHED' when offSale => Pill(texts.rideOffSalePill, AppColors.danger),
      'PUBLISHED' => Pill(texts.ridePublished, AppColors.greenText),
      _ => Pill(texts.tripNotOnSale, AppColors.orangeText),
    };
  }
}

class Warning extends StatelessWidget {
  const Warning(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w500));
}

class Note extends StatelessWidget {
  const Note(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(color: AppColors.muted));
}

class Problem extends StatelessWidget {
  const Problem(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(liveRegion: true, child: Text(text, style: const TextStyle(color: AppColors.danger)));
}

/// A field that opens something to choose from, such as a calendar.
class PickField extends StatelessWidget {
  const PickField({super.key, required this.label, required this.value, required this.icon, required this.onTap, this.error, this.onClear});

  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback onTap;
  final String? error;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          suffixIcon: value != null && onClear != null
              ? IconButton(tooltip: '${Texts.of(context).ownRemove}: $label', onPressed: onClear, icon: const Icon(Icons.close))
              : Icon(icon),
        ),
        child: value == null ? null : Text(value!),
      ),
    ),
  );
}

/// A step that cannot be taken back asks once more.
Future<bool> isSure(BuildContext context, String question) async {
  final texts = Texts.of(context);
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(question),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(texts.no)),
        TextButton(onPressed: () => Navigator.pop(context, true), child: Text(texts.yes)),
      ],
    ),
  );
  return (answer ?? false) && context.mounted;
}
