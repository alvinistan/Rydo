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

  @override
  String get signIn => 'පිවිසෙන්න';

  @override
  String get signInOrRegister => 'පිවිසෙන්න හෝ ලියාපදිංචි වන්න';

  @override
  String get signOut => 'ඉවත් වන්න';

  @override
  String get phoneTitle => 'ඔබේ ජංගම දුරකථන අංකය කුමක්ද?';

  @override
  String get phoneHelp =>
      'අපි ඉලක්කම් 6ක කේතයක් SMS මගින් එවන්නෙමු. නව අංක සඳහා ගිණුමක් ස්වයංක්‍රීයව සෑදේ.';

  @override
  String get phoneNumber => 'ජංගම දුරකථන අංකය';

  @override
  String get sendCode => 'කේතය එවන්න';

  @override
  String get codeTitle => 'කේතය ඇතුළත් කරන්න';

  @override
  String codeSentTo(String phone) {
    return '$phone වෙත යවන ලදී';
  }

  @override
  String get changeNumber => 'අංකය වෙනස් කරන්න';

  @override
  String get codeLabel => 'ඉලක්කම් 6ක කේතය';

  @override
  String codeWait(String seconds) {
    return 'තත්පර $secondsකින් නව කේතයක් ඉල්ලිය හැක.';
  }

  @override
  String get codeAgain => 'නව කේතයක් එවන්න';

  @override
  String get confirm => 'තහවුරු කරන්න';

  @override
  String get errorPhone =>
      'ශ්‍රී ලංකා ජංගම අංකයක් ඇතුළත් කරන්න, උදාහරණ 077 123 4567.';

  @override
  String get errorCode => 'කේතය වැරදියි හෝ කල් ඉකුත් වී ඇත.';

  @override
  String get errorTooMany => 'උත්සාහයන් වැඩියි. මඳක් රැඳී නැවත උත්සාහ කරන්න.';

  @override
  String get errorSms => 'දැන් SMS යැවිය නොහැක. පසුව නැවත උත්සාහ කරන්න.';

  @override
  String get errorSuspended => 'මෙම ගිණුම අත්හිටුවා ඇත. සහාය අංශය අමතන්න.';

  @override
  String get errorConnection => 'සේවාවට සම්බන්ධ විය නොහැක. නැවත උත්සාහ කරන්න.';

  @override
  String get account => 'මගේ ගිණුම';

  @override
  String get accountName => 'ඔබේ නම';

  @override
  String get accountLanguage => 'පණිවිඩ සඳහා භාෂාව';

  @override
  String get save => 'සුරකින්න';

  @override
  String get saved => 'සුරකින ලදී';

  @override
  String get errorName => 'ඔබේ නම ඇතුළත් කරන්න.';
}
