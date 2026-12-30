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

  @override
  String get checkDraft => 'තවම යවා නැත';

  @override
  String get checkPending => 'පරීක්ෂා කරමින්';

  @override
  String get checkMoreInfo => 'නිවැරදි කරන්න';

  @override
  String get checkVerified => 'තහවුරු කළා';

  @override
  String get checkRejected => 'පිළිගත්තේ නැත';

  @override
  String get checkSuspended => 'අත්හිටුවා ඇත';

  @override
  String get paperNeeded => 'අවශ්‍යයි';

  @override
  String get paperReceived => 'ලැබුණා';

  @override
  String get paperAccepted => 'අනුමතයි';

  @override
  String get paperRejected => 'නැවත යවන්න';

  @override
  String get paperExpired => 'කල් ඉකුත් වී ඇත';

  @override
  String get paperUpload => 'උඩුගත කරන්න';

  @override
  String get paperReplace => 'අලුත් එකක් යවන්න';

  @override
  String paperEnds(String date) {
    return '$date දින අවසන් වේ';
  }

  @override
  String get paperEndDate => 'අවසන් වන දිනය';

  @override
  String get docLicenceFront => 'රියදුරු බලපත්‍රය, ඉදිරිපස';

  @override
  String get docLicenceBack => 'රියදුරු බලපත්‍රය, පසුපස';

  @override
  String get docPhoto => 'ඔබේ ඡායාරූපය';

  @override
  String get docOther => 'වෙනත් ලේඛනයක්';

  @override
  String get sendForCheck => 'පරීක්ෂාවට යවන්න';

  @override
  String get fullName => 'සම්පූර්ණ නම';

  @override
  String get licenceNumber => 'රියදුරු බලපත්‍ර අංකය';

  @override
  String driverAdded(String company) {
    return '$company ඔබව එක් කළා';
  }

  @override
  String get driverNoCompany => 'තවම කිසිදු සමාගමක් මෙම අංකය එක් කර නැත';

  @override
  String get driverNoCompanyHelp =>
      'ඔබේ ජංගම අංකය එක් කරන ලෙස සමාගමෙන් ඉල්ලන්න. ඉන්පසු මෙහි එන්න.';

  @override
  String get driverJoinNote =>
      'මෙය ඔබේම පිවිසුමයි. ගාස්තු සමාගමට ගෙවන නිසා මෙහි බැංකු ගිණුමක් අවශ්‍ය නැත.';

  @override
  String get driverPapers => 'ඔබේ ලේඛන';

  @override
  String get driverJoin => 'එක්වන්න';

  @override
  String get takePhoto => 'ඡායාරූපයක් ගන්න';

  @override
  String get choosePhoto => 'ඡායාරූපයක් තෝරන්න';

  @override
  String get driverChecking =>
      'අපි ඔබේ ලේඛන පරීක්ෂා කරනවා. අනුමත වූ පසු ඔබට රිය පැදවිය හැක.';

  @override
  String get driverReady => 'ඔබේ ලේඛන අනුමතයි.';

  @override
  String get daysOff => 'නිවාඩු දින';

  @override
  String get daysOffNone => 'සැලසුම් කර නැත';

  @override
  String get errorFullName => 'සම්පූර්ණ නම ඇතුළත් කරන්න.';

  @override
  String get errorLicence => 'බලපත්‍රයේ ඇති පරිදි අංකය ඇතුළත් කරන්න.';

  @override
  String get errorLicenceUsed =>
      'වෙනත් රියදුරෙකු මෙම අංකය භාවිත කරයි. පරීක්ෂා කරන්න.';

  @override
  String get errorEndDate => 'ඉදිරි දිනයක් ඇතුළත් කරන්න.';

  @override
  String get errorFileType => 'JPEG හෝ PNG පින්තූරයක් හෝ PDF එකක් යවන්න.';

  @override
  String get errorFileLarge => 'ගොනුව විශාල වැඩියි. සීමාව 10 MB.';

  @override
  String get errorPapersMissing => 'සමහර ලේඛන තවම නැත.';

  @override
  String get errorLocked =>
      'මේවා පරීක්ෂා කරමින් හෝ අනුමතයි. වෙනස් කිරීමට සහාය අමතන්න.';

  @override
  String get yes => 'ඔව්';

  @override
  String get no => 'නැත';

  @override
  String get placeFind => 'නගරයක් හෝ ස්ථානයක් ලියන්න';

  @override
  String get placeNoneFound => 'ස්ථානයක් හමු නොවීය';
}
