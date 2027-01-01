import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'format.dart';
import 'screens.dart';
import 'theme.dart';

/// How many women and men travel. Names appear only after the admin or the clock has released them.
class PassengerNumbers extends StatelessWidget {
  const PassengerNumbers(this.numbers, {super.key});

  final PassengerSummary numbers;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final waits = numbers.status == PassengerReleaseStatus.notReleased || numbers.status == PassengerReleaseStatus.scheduled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Line(texts.goPassengers, '${numbers.passengers}'),
        Line(texts.privWomen, '${numbers.women}'),
        Line(texts.privMen, '${numbers.men}'),
        if (numbers.notStated > 0) Line(texts.privNotStated, '${numbers.notStated}'),
        Line(texts.privSeats, '${numbers.seats}'),
        Line(texts.privBookings, '${numbers.bookings}'),
        if (waits)
          Text(
            switch (numbers.releasesAt) {
              final at? => texts.privFrom(Format.of(context).dayTime(at)),
              null => texts.privWaits,
            },
            style: const TextStyle(color: AppColors.muted),
          ),
      ],
    );
  }
}

/// Whether a passenger is a woman or a man. Owners and drivers see only the numbers.
class GenderChoice extends StatelessWidget {
  const GenderChoice({super.key, required this.value, required this.onChanged, this.error});

  final PassengerGender? value;
  final ValueChanged<PassengerGender> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(texts.genderTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
        Wrap(
          spacing: 8,
          children: [
            for (final one in PassengerGender.values)
              ChoiceChip(
                label: Text(switch (one) {
                  PassengerGender.female => texts.genderWoman,
                  PassengerGender.male => texts.genderMan,
                  PassengerGender.undisclosed => texts.genderNone,
                }),
                selected: one == value,
                onSelected: (_) => onChanged(one),
              ),
          ],
        ),
        if (error case final error?) Text(error, style: const TextStyle(color: AppColors.danger)),
      ],
    );
  }
}
