import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'api/marketplace_api.dart';

/// Names, days and amounts in the language of the reader. Times are those of Sri Lanka, wherever the phone is.
class Format {
  Format(this.language);

  Format.of(BuildContext context) : language = Localizations.localeOf(context).languageCode;

  /// Sri Lanka has no summer time.
  static const _offset = Duration(hours: 5, minutes: 30);

  final String language;

  /// The moment as the clock in Sri Lanka shows it.
  static DateTime there(DateTime moment) {
    final local = moment.toUtc().add(_offset);
    return DateTime(local.year, local.month, local.day, local.hour, local.minute);
  }

  /// The moment at which the clock in Sri Lanka shows this time on this day.
  static DateTime moment(DateTime day, TimeOfDay time) =>
      DateTime.utc(day.year, day.month, day.day, time.hour, time.minute).subtract(_offset);

  /// Today there, without a time.
  static DateTime today() => DateUtils.dateOnly(there(DateTime.now()));

  /// A day as the server writes it, such as 2026-12-30.
  static String isoDay(DateTime day) => DateFormat('yyyy-MM-dd', 'en').format(day);

  String own(String english, String? tamil, String? sinhala) =>
      switch (language) { 'ta' => tamil, 'si' => sinhala, _ => null } ?? english;

  String place(PlaceName place) => own(place.nameEn, place.nameTa, place.nameSi);

  /// Weekday and day.
  String day(DateTime day) => DateFormat.MMMEd(language).format(day);

  /// The short name of a day of the week. 1 is Monday.
  String weekday(int number) => DateFormat.E(language).format(DateTime(2024, 1, number));

  /// Only the time of a moment.
  String time(DateTime moment) => DateFormat.jm(language).format(there(moment));

  /// Weekday, day and time of a moment.
  String dayTime(DateTime moment) => '${day(there(moment))}, ${time(moment)}';

  /// With one digit after the point, such as 4.8.
  String average(num value) => NumberFormat.decimalPatternDigits(locale: language, decimalDigits: 1).format(value);

  String money(num amount) =>
      'LKR ${NumberFormat.decimalPatternDigits(locale: language, decimalDigits: amount == amount.roundToDouble() ? 0 : 2).format(amount)}';
}
