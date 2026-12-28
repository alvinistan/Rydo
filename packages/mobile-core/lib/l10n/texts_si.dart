// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Sinhala Sinhalese (`si`).
class TextsSi extends Texts {
  TextsSi([String locale = 'si']) : super(locale);

  @override
  String get appPassenger => 'මගියා';

  @override
  String get appOwner => 'හිමිකරු';

  @override
  String get appAdmin => 'පරිපාලනය';

  @override
  String get appDriver => 'රියදුරු';

  @override
  String get language => 'භාෂාව';

  @override
  String get navigation => 'ප්‍රධාන මෙනුව';

  @override
  String get skipToContent => 'අන්තර්ගතයට යන්න';

  @override
  String get home => 'මුල් පිටුව';

  @override
  String get passengerWelcome =>
      'ආසනයක් බෙදාගන්න, දිනපතා වෑන් රථයක යන්න, නැතහොත් සම්පූර්ණ වෑන් රථයක් කුලියට ගන්න';

  @override
  String get ownerWelcome => 'ඔබේ වාහන, රියදුරන් සහ ගමන් කළමනාකරණය කරන්න';

  @override
  String get adminWelcome => 'වෙළඳපොළ කළමනාකරණය කරන්න';

  @override
  String get driverWelcome => 'ඔබේ ගමන් සහ මගීන්';

  @override
  String get comingSoon =>
      'මෙම සේවාව ගොඩනැගෙමින් පවතී. විශේෂාංග සූදානම් වූ විට මෙහි දිස්වේ.';

  @override
  String get serviceStatus => 'සේවා තත්ත්වය';

  @override
  String get statusChecking => 'සම්බන්ධතාවය පරීක්ෂා කරමින්';

  @override
  String get statusOnline => 'සම්බන්ධයි';

  @override
  String get statusOffline =>
      'සේවාවට සම්බන්ධ විය නොහැක. ඔබේ අන්තර්ජාල සම්බන්ධතාවය පරීක්ෂා කර නැවත උත්සාහ කරන්න.';

  @override
  String get tryAgain => 'නැවත උත්සාහ කරන්න';

  @override
  String get loading => 'පූරණය වෙමින්';

  @override
  String get errorTitle => 'යම් දෝෂයක් සිදුවිය';

  @override
  String get errorBody =>
      'නැවත උත්සාහ කරන්න. දිගටම සිදුවන්නේ නම් සහාය අංශය අමතන්න.';

  @override
  String get notFoundTitle => 'පිටුව හමු නොවීය';

  @override
  String get notFoundBody =>
      'පිටුව වෙනත් තැනකට ගෙන ගොස් හෝ සබැඳිය වැරදි විය හැක.';

  @override
  String get goHome => 'මුල් පිටුවට යන්න';
}
