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

  @override
  String get goHeading => 'ඔබ යන්නේ කොහේද?';

  @override
  String get goSeats => 'ආසන වෙන්කිරීම';

  @override
  String get goVan => 'සම්පූර්ණ වෑන් රථය කුලියට';

  @override
  String get goCar => 'කාර් හවුල් ගමන්';

  @override
  String goSoon(String service) {
    return '$service ළඟදීම ආරම්භ වේ.';
  }

  @override
  String get goSoonHelp => 'දැන් ආසන වෙන් කළ හැකියි.';

  @override
  String get goFrom => 'පිටත් වන ස්ථානය';

  @override
  String get goTo => 'ගමනාන්තය';

  @override
  String get goDate => 'දිනය';

  @override
  String get goPassengers => 'මගීන්';

  @override
  String get goFind => 'ආසන සොයන්න';

  @override
  String get goDaily => 'දිනපතා වෑන් බලන්න';

  @override
  String get goPlaces => 'වෙනස් ස්ථාන දෙකක් තෝරන්න.';

  @override
  String get goTitle => 'ගෙදර යනවාද? වෑන් රථය බෙදාගන්න.';

  @override
  String get goIntro => 'වෑන් රථ බොහෝ විට හිස්ව ආපසු යයි. එකක ආසනයක් ගන්න.';

  @override
  String get goChecked => 'පරීක්ෂා කළ වෑන් සහ රියදුරන්';

  @override
  String get goCheckedHelp => 'අපි පළමුව ලේඛන සහ ආසන ගණන පරීක්ෂා කරමු.';

  @override
  String get goPriceStays => 'මිල වෙනස් නොවේ';

  @override
  String get goPriceStaysHelp => 'ඔබ වෙන් කළ මිල පමණක් ගෙවන්න.';

  @override
  String findCount(String people, String count) {
    return '$people දෙනෙකුට ඉඩ ඇති වෑන්: $count';
  }

  @override
  String findTitle(String from, String to) {
    return '$from සිට $to දක්වා';
  }

  @override
  String get findNone => 'මෙම දිනයේ හිස් ආසන ඇති වෑන් නැත';

  @override
  String get findNoneHelp =>
      'හිමිකරුවන් බොහෝ විට පෙර දින සවස පළ කරයි. වෙනත් දිනයක්ද උත්සාහ කරන්න.';

  @override
  String get findNoneFiltered => 'මෙම පෙරහන්වලට ගැළපෙන වෑන් නැත';

  @override
  String get findClear => 'පෙරහන් ඉවත් කරන්න';

  @override
  String get findFilters => 'පෙරහන්';

  @override
  String findShow(String count) {
    return 'වෑන් පෙන්වන්න: $count';
  }

  @override
  String get findAir => 'වායුසමනය';

  @override
  String get findAc => 'ඒසී';

  @override
  String get findNoAc => 'ඒසී නැත';

  @override
  String get findSize => 'වාහනයේ ප්‍රමාණය (මගී ආසන)';

  @override
  String get findBrand => 'වෙළඳ නාමය';

  @override
  String get findComfort => 'පහසුකම්';

  @override
  String get findHighRoof => 'උස් වහලය';

  @override
  String get findKind => 'ගමන් වර්ගය';

  @override
  String get findReturn => 'ආපසු ගමන';

  @override
  String get findDaily => 'දිනපතා වෑන්';

  @override
  String get findPrice => 'ආසනයක මිල';

  @override
  String get findPriceFrom => 'අවම, රු.';

  @override
  String get findPriceTo => 'උපරිම, රු.';

  @override
  String findSeatsLeft(String count) {
    return 'ඉතිරි ආසන: $count';
  }

  @override
  String get findPerSeat => 'ආසනයකට';

  @override
  String get findVerified => 'තහවුරු කළා';

  @override
  String findBags(String count) {
    return 'විශාල බෑග්: $count';
  }

  @override
  String findBack(String day) {
    return '$day දින සියලු වෑන්';
  }

  @override
  String seatChoose(String count) {
    return 'තෝරන්න ආසන: $count';
  }

  @override
  String get seatChooseButton => 'ආසන තෝරන්න';

  @override
  String get seatFront => 'වෑන් රථයේ ඉදිරිපස';

  @override
  String get seatFree => 'හිස්';

  @override
  String get seatYours => 'ඔබේ';

  @override
  String get seatBooked => 'වෙන් කළ';

  @override
  String get seatHeld => 'රඳවා ඇත';

  @override
  String get seatNotSold => 'නොමැත';

  @override
  String get seatWomen => 'කාන්තා';

  @override
  String seatOne(String label) {
    return 'ආසනය $label';
  }

  @override
  String seatMany(String labels) {
    return 'ආසන $labels';
  }

  @override
  String get seatNoneChosen => 'ආසනයක් තෝරා නැත';

  @override
  String get seatHoldNote =>
      'රඳවා ඇති ආසනයකට කෙනෙක් ගෙවමින් සිටී. එය නැවත හිස් විය හැක.';

  @override
  String get seatWomenNote =>
      'කාන්තා ලෙස සලකුණු කළ ආසන කාන්තාවන්ට පමණක් වෙන් කළ හැක.';

  @override
  String get seatFirstNote =>
      'තවම කිසිවෙකු වෙන් කර නැත. කෙනෙකු පළමුව සම්පූර්ණ වෑන් රථය කුලියට ගතහොත් මෙම ආසන විකිණීමට නැත.';

  @override
  String get tripDetailsTitle => 'ගමනේ විස්තර';

  @override
  String get tripInVan => 'මෙම වෑන් රථයේ';

  @override
  String tripSeatCount(String count) {
    return 'මගී ආසන: $count';
  }

  @override
  String get tripCancelling => 'අවලංගු කිරීම';

  @override
  String refundStepDays(String days, String percent) {
    return 'පිටත් වීමට දින $daysක් හෝ ඊට පෙර: $percent% ආපසු';
  }

  @override
  String refundStepHours(String hours, String percent) {
    return 'පිටත් වීමට පැය $hoursක් හෝ ඊට පෙර: $percent% ආපසු';
  }

  @override
  String refundStepLast(String percent) {
    return 'ඉන්පසු, පිටත් වන තුරු: $percent% ආපසු';
  }

  @override
  String refundStepAll(String percent) {
    return 'පිටත් වන තුරු: $percent% ආපසු';
  }

  @override
  String get refundStepNone => 'පිටත් වූ පසු මුදල් ආපසු නොලැබේ.';

  @override
  String cancelNow(String percent, String time) {
    return '$time දක්වා අවලංගු කළහොත් $percent% ආපසු ලැබේ.';
  }

  @override
  String get payEachSeat => 'එක් ආසනයක්';

  @override
  String get payYourSeats => 'ඔබේ ආසන';

  @override
  String get payTotal => 'එකතුව';

  @override
  String get goOn => 'ඉදිරියට';

  @override
  String get stopsTitle => 'නැගීම සහ බැසීම';

  @override
  String get stopsPickup => 'ඔබව රැගෙන යා යුත්තේ කොහෙන්ද?';

  @override
  String get stopsDropoff => 'ඔබ බසින්නේ කොහෙන්ද?';

  @override
  String get whoTitle => 'ගමන් කරන්නේ කවුද?';

  @override
  String get whoYou => 'ඔබ';

  @override
  String get whoWomanNeeded =>
      'මෙම ආසනය වෙන් කළ හැක්කේ කාන්තාවකට පමණි. වෙනත් ආසනයක් තෝරන්න.';

  @override
  String get whoPrivacy =>
      'සමාගමට සහ රියදුරාට පෙනෙන්නේ ගමන් කරන කාන්තාවන් සහ පිරිමින් ගණන පමණි. ගමනට පෙර අපේ කණ්ඩායම ඔවුන්ට නම්, අංක සහ ස්ථාන පෙන්වයි.';

  @override
  String get whoPay => 'ගෙවීමට ඉදිරියට';

  @override
  String get payTitle => 'පරීක්ෂා කර ගෙවන්න';

  @override
  String payHeld(String time) {
    return 'ඔබේ ආසන තව මිනිත්තු $timeක් රඳවා තබයි';
  }

  @override
  String payLine(String count, String price) {
    return 'ආසන: $count × $price';
  }

  @override
  String get payNoChange =>
      'මෙම මිල වෙනස් නොවේ. අමතර ගාස්තුවකට පළමුව ඔබේ අනුමැතිය අවශ්‍යයි.';

  @override
  String get noticeTitle => 'ඔබේ වෑන් රථය වෙනස් විය හැක';

  @override
  String get noticeText =>
      'මුල් වෑන් රථයට ප්‍රමාණවත් වෙන්කිරීම් නොලැබුණහොත්, ඔබේ වෙන්කිරීම එම මාර්ගයේ එම දිනයේම ධාවනය වන සුදුසු වෙනත් වෑන් රථයකට මාරු කළ හැක. ඔබට කලින් දැනුම් දෙන අතර යාවත්කාලීන වාහන සහ ගමන් විස්තර ලබා දෙනු ඇත.';

  @override
  String get noticeRight =>
      'එසේ වුවහොත්, ඔබට එය ප්‍රතික්ෂේප කර මුදල් ආපසු ගැනීම හෝ වෙනත් ගමනක් තෝරා ගත හැක.';

  @override
  String get noticeTick => 'මගේ වෑන් රථය වෙනස් විය හැකි බව මට තේරෙනවා';

  @override
  String payButton(String amount) {
    return '$amount ගෙවන්න';
  }

  @override
  String get payTick => 'ගෙවීමට ඉහත කොටුව සලකුණු කරන්න';

  @override
  String get payGiveUp => 'මෙම ආසන අතහරින්න';

  @override
  String get payNotYet =>
      'අන්තර්ජාල ගෙවීම් තවම නැත. කාලය අවසන් වූ විට ඔබේ ආසන නැවත විකිණීමට යයි.';

  @override
  String get payTestTitle => 'පරීක්ෂණ ගෙවීම';

  @override
  String get payTestHelp =>
      'තවම ගෙවීම් සමාගමක් සම්බන්ධ කර නැත. මුදල් ගන්නේ නැත. පරීක්ෂණය අවසන් වන ආකාරය තෝරන්න.';

  @override
  String get payTestGood => 'ගෙවීම සාර්ථකයි';

  @override
  String get payTestBad => 'ගෙවීම අසාර්ථකයි';

  @override
  String get payFailed =>
      'ගෙවීම සාර්ථක නොවීය. කිසිවක් ගෙන නැත. ඔබට නැවත උත්සාහ කළ හැක.';

  @override
  String get payTooLate =>
      'ආසන අවසන් වූ පසු ඔබේ ගෙවීම ලැබුණි. අපි මුදල් ආපසු එවන්නෙමු.';

  @override
  String get payOver => 'ඔබේ කාලය අවසන්';

  @override
  String get payOverHelp =>
      'ආසන නැවත විකිණීමට ගියා. ඔබෙන් කිසිවක් ගෙන නැත. ඉදිරියට යාමට නැවත තෝරන්න.';

  @override
  String get payChooseAgain => 'නැවත ආසන තෝරන්න';

  @override
  String get bookedTitle => 'ඔබේ ආසන වෙන් කර ඇත';

  @override
  String bookedReference(String reference) {
    return 'වෙන්කිරීම $reference';
  }

  @override
  String bookedVan(String plate, String driver) {
    return 'වෑන් $plate, රියදුරු $driver';
  }

  @override
  String get ticketYours => 'ඔබේ ටිකට්';

  @override
  String get ticketShow => 'මගේ ටිකට් පෙන්වන්න';

  @override
  String get ticketReady => 'නැගීමට සූදානම්';

  @override
  String get ticketUsed => 'භාවිත කළා';

  @override
  String get ticketPassenger => 'මගියා';

  @override
  String get ticketSeat => 'ආසනය';

  @override
  String get ticketHelp =>
      'මෙය රියදුරුට පෙන්වන්න. එය ක්‍රියා කරන්නේ එක් වරක් පමණි.';

  @override
  String get mineTitle => 'මගේ ගමන්';

  @override
  String get mineComing => 'ඉදිරියේදී';

  @override
  String get minePast => 'පසුගිය';

  @override
  String get mineNone => 'ඔබට තවම ගමන් නැත.';

  @override
  String get minePay => 'දැන් ගෙවන්න';

  @override
  String get mineUnpaid => 'තවම ගෙවා නැත';

  @override
  String get mineConfirmed => 'තහවුරුයි';

  @override
  String get mineCompleted => 'අවසන්';

  @override
  String get mineCancelled => 'අවලංගුයි';

  @override
  String get mineExpired => 'නියමිත වේලාවට ගෙවා නැත';

  @override
  String get mineMissed => 'ගමන් කළේ නැත';

  @override
  String get errorSeatTaken =>
      'මෙම ආසනවලින් එකක් තවදුරටත් හිස් නැත. වෙනත් ආසනයක් තෝරන්න.';

  @override
  String get errorTripGone =>
      'මෙම ගමන තවදුරටත් වෙන් කළ නොහැක. වෙනත් වෑන් රථයක් සොයන්න.';

  @override
  String get errorManyUnpaid =>
      'ඔබට නොගෙවූ වෙනත් වෙන්කිරීම් ඇත. පළමුව ඒවා ගෙවන්න හෝ අතහරින්න.';

  @override
  String get errorPassengers => '1 සිට 20 දක්වා අංකයක් ඇතුළත් කරන්න.';

  @override
  String get findAfternoon => 'දහවල්';

  @override
  String get findEvening => 'සවස';

  @override
  String get hireFind => 'සම්පූර්ණ වෑන් සොයන්න';

  @override
  String hireTitle(String from, String to) {
    return 'සම්පූර්ණ වෑන්, $from සිට $to දක්වා';
  }

  @override
  String hireCount(String count) {
    return 'ස්ථාවර මිලට සම්පූර්ණ වෑන්: $count';
  }

  @override
  String get hireNone => 'මෙම දිනයේ ස්ථාවර මිලට සම්පූර්ණ වෑන් නැත';

  @override
  String get hireThePrice => 'සම්පූර්ණ වෑන් එකට';

  @override
  String get hireOther => 'වෙනත් දෙයක් අවශ්‍යද?';

  @override
  String get hireOtherHelp =>
      'ඔබේ වේලාව, නැවතුම් සහ බෑග් කියන්න. හිමිකරුවන් මිලක් එවයි.';

  @override
  String get hireAsk => 'හිමිකරුවන්ගෙන් මිලක් අසන්න';

  @override
  String get hireOnlyYou => 'ඔබේ කණ්ඩායම පමණක් ගමන් කරයි';

  @override
  String get hireFirstNote =>
      'මෙම වෑන් එකේ ආසන ද වෙන් කළ හැක. පළමුව තහවුරු වන වෙන්කිරීම තීරණය කරයි. එබැවින් ගෙවා ඔබේ කරගන්න.';

  @override
  String get hireButton => 'සම්පූර්ණ වෑන් එක කුලියට ගන්න';

  @override
  String get hireContact => 'රියදුරුට ඇමතිය හැක්කේ කාටද?';

  @override
  String get hireVan => 'සම්පූර්ණ වෑන්';

  @override
  String hirePeople(String count) {
    return 'මගීන් $count';
  }

  @override
  String hireHeld(String time) {
    return 'මෙම වෑන් එක ඔබට $time දක්වා තබා ඇත';
  }

  @override
  String get hirePayNotYet =>
      'මාර්ගගත ගෙවීම් තවම නැත. කාලය අවසන් වූ විට වෑන් එක නැවත නිදහස් වේ.';

  @override
  String get hireGiveUp => 'මෙම වෑන් එක අත්හරින්න';

  @override
  String get hireOverHelp =>
      'වෑන් එක තවදුරටත් තබා නැත. ඔබෙන් කිසිවක් අය කර නැත.';

  @override
  String get hireBooked => 'ඔබේ වෑන් එක වෙන් කර ඇත';

  @override
  String get hireAskTitle => 'පෞද්ගලික වෑන් එකක් ඉල්ලන්න';

  @override
  String get hireTime => 'නැගීමේ වේලාව';

  @override
  String get hireBags => 'විශාල බෑග්';

  @override
  String get hireSize => 'වාහනයේ ප්‍රමාණය';

  @override
  String get hireAnySize => 'ගැළපෙන ඕනෑම ප්‍රමාණයක්';

  @override
  String get hireAc => 'වායුසමනය කළ';

  @override
  String get hireNote => 'හිමිකරුවන් දැනගත යුතු දෙයක් තිබේද?';

  @override
  String get hireSend => 'හිමිකරුවන්ට යවන්න';

  @override
  String get hireFree => 'නොමිලේ. ඔබ මිලක් පිළිගත්තොත් පමණක් ගෙවයි.';

  @override
  String hirePrices(String count) {
    return 'ඔබට මිල ගණන්: $count';
  }

  @override
  String hireWaiting(String time) {
    return 'තවම මිලක් නැත. හිමිකරුවන්ට $time දක්වා පිළිතුරු දිය හැක.';
  }

  @override
  String hireValid(String time) {
    return '$time දක්වා මිලක් පිළිගත හැක.';
  }

  @override
  String get hireAccept => 'පිළිගන්න';

  @override
  String get hireIncluded => 'ඇතුළත්';

  @override
  String get hireExtra => 'ඔබ අමතරව ගෙවන්නේ';

  @override
  String get hireFuel => 'ඉන්ධන';

  @override
  String get hireTolls => 'මාර්ග ගාස්තු';

  @override
  String get hireParking => 'රථගාල් ගාස්තු';

  @override
  String hireWaitingHours(String count) {
    return 'රැඳී සිටීම, පැය: $count';
  }

  @override
  String hireExtraHour(String amount) {
    return 'අමතර රැඳී සිටින පැයකට $amount';
  }

  @override
  String get hireStop => 'ඉල්ලීම නවත්වන්න';

  @override
  String get hireMine => 'ඔබේ මිල ඉල්ලීම්';

  @override
  String get hireOpen => 'මිල ගණන් බලාපොරොත්තුවෙන්';

  @override
  String get hireEnded => 'අවසන්';

  @override
  String get hireSee => 'මිල ගණන් බලන්න';

  @override
  String get hireBeingPaid => 'ඔබ මෙම මිල ගෙවමින්';

  @override
  String get errorVanGone =>
      'මෙම වෑන් එක තවදුරටත් නිදහස් නැත. වෙනත් එකක් තෝරන්න.';

  @override
  String get errorVanSmall => 'මෙම වෑන් එකේ ප්‍රමාණවත් ආසන නැත.';

  @override
  String get errorHireTime =>
      'මෙතැන් සිට අවම වශයෙන් පැය 3කට පසු වේලාවක් තෝරන්න.';

  @override
  String get errorHirePaying =>
      'ඔබ දැනටමත් මිලක් පිළිගෙන ඇත. පළමුව එය ගෙවන්න හෝ අත්හරින්න.';

  @override
  String get errorHireMany => 'විවෘත ඉල්ලීම් වැඩියි. පළමුව එකක් නවත්වන්න.';

  @override
  String get errorHireEnded => 'මෙම ඉල්ලීම දැනටමත් අවසන් වී ඇත.';

  @override
  String get errorBags => '0 සිට 100 දක්වා අංකයක් ඇතුළත් කරන්න.';

  @override
  String get extraTitle => 'අමතර ගාස්තුව';

  @override
  String get extraMany => 'අමතර ගාස්තු';

  @override
  String extraAsks(String company) {
    return '$company ඉල්ලන්නේ';
  }

  @override
  String get extraRule =>
      'ඔබ අනුමත නොකළහොත් කිසිවක් එකතු නොවේ. කෙසේ වුවත් ගමන සිදු වේ.';

  @override
  String extraApprove(String amount) {
    return '$amount අනුමත කරන්න';
  }

  @override
  String get extraReject => 'අනුමත නොකරන්න';

  @override
  String get extraAgreed => 'එකඟ වූ මිල';

  @override
  String get extraThis => 'මෙම අමතර මුදල';

  @override
  String get extraEarlier => 'කලින් අනුමත කළ අමතර මුදල්';

  @override
  String get extraTotal => 'නව එකතුව';

  @override
  String get extraLook => 'බලා පිළිතුරු දෙන්න';

  @override
  String get extraWaiting => 'ඔබේ පිළිතුර බලාපොරොත්තුවෙන්';

  @override
  String get extraApproved => 'අනුමතයි, තවම ගෙවා නැත';

  @override
  String get extraRejected => 'අනුමත කළේ නැත';

  @override
  String get extraPaid => 'ගෙවා ඇත';

  @override
  String get extraGone =>
      'මෙම ගාස්තුවට දැනටමත් පිළිතුරු දී, ගෙවා හෝ ආපසු ගෙන ඇත.';

  @override
  String get extraPayNotYet =>
      'මාර්ගගත ගෙවීම තවම නැත. ඔබේ අනුමැතිය සුරකින ලදී.';

  @override
  String get extraRefund =>
      'ඔබ ගෙවන අතරතුර මෙම ගාස්තුව ආපසු ගන්නා ලදී. මුදල ඔබට ආපසු ලැබේ.';

  @override
  String get extraWaitTime => 'රැඳී සිටි කාලය';

  @override
  String get extraStop => 'අමතර නැවතුම';

  @override
  String get extraRoute => 'මාර්ගය වෙනස් කිරීම';

  @override
  String get extraNight => 'රාත්‍රී ගාස්තුව';

  @override
  String get extraToll => 'මාර්ග ගාස්තුව';

  @override
  String get extraParking => 'රථ ගාල් ගාස්තුව';

  @override
  String get extraOther => 'වෙනත් දෙයක්';

  @override
  String get extraTakenBack => 'ආපසු ගත්තා';

  @override
  String get movedTitle => 'ඔබේ වෑන් රථය වෙනස් වී ඇත';

  @override
  String movedTo(String company) {
    return 'ඔබව $company වෙත මාරු කර ඇත';
  }

  @override
  String movedWhy(String company) {
    return '$company වෑන් රථය වෙන් කළේ ස්වල්ප දෙනෙකි. එම මාර්ගයේම, එම දිනයේම වෙනත් වෑන් රථයක ඔබට දැන් ආසනයක් ඇත.';
  }

  @override
  String get movedCanSay => 'ඔබට එපා යැයි කිව හැකිය.';

  @override
  String get movedChanges => 'වෙනස් වන දේ';

  @override
  String get movedCompany => 'සමාගම';

  @override
  String get movedLeaves => 'පිටත් වන වේලාව';

  @override
  String get movedSeats => 'ආසන';

  @override
  String get movedPaid => 'ඔබ ගෙවූ මුදල';

  @override
  String get movedMore => 'තව ගෙවිය යුතු මුදල';

  @override
  String movedProtected(String company) {
    return '$company අය කරන මුදල කුමක් වුවත්, ඔබේ තහවුරු කළ මිල වෙනස් නොවේ.';
  }

  @override
  String movedAnswerBy(String time) {
    return '$time ට පෙර පිළිතුරු දෙන්න.';
  }

  @override
  String movedSilent(String company) {
    return 'ඔබ පිළිතුරු නොදුන්නොත්, ඔබ $company සමඟ ගමන් කරයි.';
  }

  @override
  String get movedSilentRefund =>
      'ඔබ පිළිතුරු නොදුන්නොත්, ඔබේ මුදල් ආපසු ලැබේ.';

  @override
  String get movedOk => 'හරි, මගේ නව ටිකට්පත පෙන්වන්න';

  @override
  String get movedOther => 'වෙනත් ගමනක් තෝරන්න';

  @override
  String get movedNo => 'එපා, මගේ මුදල් ආපසු දෙන්න';

  @override
  String get movedOtherHelp =>
      'මෙම වෑන් රථ එම මාර්ගයේම, එම දිනයේම ධාවනය වේ. ආසන මිල කුමක් වුවත් ඔබ තව කිසිවක් ගෙවන්නේ නැත.';

  @override
  String get movedNone => 'වෙනත් කිසිදු වෑන් රථයක ඔබට ප්‍රමාණවත් හිස් ආසන නැත.';

  @override
  String get movedTake => 'මෙම ගමන ගන්න';

  @override
  String get movedNoTrip => 'කිසිදු ගමනක් මට නොගැළපේ, මුදල් ආපසු දෙන්න';

  @override
  String movedFree(String count) {
    return 'හිස් ආසන: $count';
  }

  @override
  String get movedSure => 'මෙම ගමන අවලංගු කර ඔබේ මුදල් ආපසු ගන්නද?';

  @override
  String get movedFee => 'අවලංගු කිරීමේ ගාස්තුව';

  @override
  String get movedBack => 'ඔබට ආපසු ලැබෙන මුදල';

  @override
  String get movedNoFee => 'වෙනස ඔබ නිසා සිදු නොවූ බැවින් ගාස්තුවක් නැත.';

  @override
  String get movedSeatGone => 'ඔබේ ආසනය වෙනත් අයෙකුට ලබා දේ.';

  @override
  String movedRefund(String amount) {
    return '$amount ආපසු දෙන්න';
  }

  @override
  String get movedGoBack => 'ආපසු යන්න';

  @override
  String get movedRefused => 'ඔබ මාරුව ප්‍රතික්ෂේප කළා';

  @override
  String get movedRefusedHelp =>
      'ගමන අවලංගුයි. ඔබේ මුදල් යැවූ විට අපි ඔබට දන්වමු.';

  @override
  String get movedLook => 'වෙනස බලා පිළිතුරු දෙන්න';

  @override
  String get movedNewTrip => 'ඔබේ නව ගමන වෙන් කර ඇත';

  @override
  String get errorMoveGone => 'මෙම ගමන තවදුරටත් තෝරාගත නොහැක. නැවත තෝරන්න.';

  @override
  String get errorMoveAnswered =>
      'පිළිතුරු දීමේ කාලය අවසන්, නැතහොත් ඔබ දැනටමත් පිළිතුරු දී ඇත.';

  @override
  String get cancelTitle => 'මෙම වෙන්කිරීම අවලංගු කරන්නද?';

  @override
  String get cancelLink => 'මෙම වෙන්කිරීම අවලංගු කරන්න';

  @override
  String get cancelBackTo => 'ඔබ ගෙවූ ආකාරයටම මුදල් ආපසු ලැබේ.';

  @override
  String get cancelGone =>
      'ඔබේ ටිකට්පත තවදුරටත් වලංගු නොවේ. ඔබේ ඉඩ අනෙක් අයට වෙන්කර ගත හැක.';

  @override
  String cancelDo(String amount) {
    return 'අවලංගු කර $amount ආපසු ගන්න';
  }

  @override
  String get cancelDoNone => 'මුදල් ආපසු නොගෙන අවලංගු කරන්න';

  @override
  String get cancelKeep => 'වෙන්කිරීම තබා ගන්න';

  @override
  String get refundTitle => 'මුදල් ආපසු ගෙවීම';

  @override
  String get refundOnWay => 'ඔබ වෙත එමින් පවතී';

  @override
  String get refundBack => 'ඔබට ආපසු ගෙවා ඇත';

  @override
  String get refundCheck => 'අපි මෙම ගෙවීම පරීක්ෂා කරමු';

  @override
  String get refundRefused => 'මෙම ආපසු ගෙවීම අනුමත කළේ නැත';

  @override
  String get refundCancelled => 'ඔබ වෙන්කිරීම අවලංගු කළා';

  @override
  String get refundCompany => 'සමාගම ගමන අවලංගු කළා';

  @override
  String get refundTwice => 'ඔබ දෙවරක් ගෙවා ඇත';

  @override
  String get refundLate => 'ඔබේ ගෙවීම ප්‍රමාද විය';

  @override
  String get refundAmount => 'මුදල නිවැරදි නොවීය';

  @override
  String get refundApproved => 'ආපසු ගෙවීම අනුමතයි';

  @override
  String get refundSent => 'ඔබේ බැංකුවට යැව්වා';

  @override
  String get refundReceived => 'මුදල් ලැබුණා';

  @override
  String get refundNotYet => 'තවම නැත';

  @override
  String get refundDepends => 'ඔබේ බැංකුව මත රඳා පවතී';

  @override
  String get refundExtra => 'අමතර ගාස්තුවක් සඳහා';

  @override
  String get refundTest =>
      'පරීක්ෂණයක් පමණි. ගෙවීම් සමාගමක් තවම සම්බන්ධ කර නැති නිසා සැබෑ මුදල් නොයැවේ.';

  @override
  String get refundNone => 'මෙම වෙන්කිරීම සඳහා ආපසු ගෙවීමක් නැත.';

  @override
  String get mineDetails => 'විස්තර';

  @override
  String get errorCancelChanged => 'ආපසු ගෙවන මුදල වෙනස් වී ඇත. නව මුදල බලන්න.';

  @override
  String get errorCancelMove =>
      'ඔබේ වෑන් රථය වෙනස් වී ඇත. පළමුව එයට පිළිතුරු දෙන්න.';

  @override
  String get errorCancelLate => 'මෙම වෙන්කිරීම තවදුරටත් අවලංගු කළ නොහැක.';

  @override
  String get goTrips => 'ඔබේ ගමන්';

  @override
  String get goTripsNone => 'දැනට ඔබට ගමන් නැත.';

  @override
  String get goTripsPast => 'අවසන් වූ ගමන්';

  @override
  String goSold(String sold, String count) {
    return 'ආසන $countන් $soldක් විකුණා ඇත';
  }

  @override
  String get goNew => 'ඔබට අලුත් ගමනක්';

  @override
  String get goAccept => 'භාරගන්න';

  @override
  String get goAccepted => 'භාරගත්තා';

  @override
  String get goCannot => 'මෙම ගමන පැදවිය නොහැකි නම් ඔබේ සමාගමට කතා කරන්න.';

  @override
  String get goStart => 'මෙම ගමන අරඹන්න';

  @override
  String goStartFrom(String time) {
    return '$time සිට ඇරඹිය හැක.';
  }

  @override
  String get goFinish => 'මෙම ගමන අවසන් කරන්න';

  @override
  String get goFinishSure => 'සියලු මගීන් බැස්සාද?';

  @override
  String get goFinishYes => 'ඔව්, ගමන අවසන් කරන්න';

  @override
  String get goNotYet => 'තවම නැත';

  @override
  String get goOnRoad => 'ගමනේ';

  @override
  String get goDone => 'ගමන සම්පූර්ණයි';

  @override
  String get goDoneHelp => 'පිටවීමට පෙර වෑන් රථයේ බෑග් තිබේදැයි බලන්න.';

  @override
  String goPassengersCount(String count) {
    return 'මගීන්: $count';
  }

  @override
  String goGetOn(String count) {
    return '$count දෙනෙක් නගිති';
  }

  @override
  String goGetOff(String count) {
    return '$count දෙනෙක් බසිති';
  }

  @override
  String get goNobody => 'තවම කිසිවෙක් වෙන්කර නැත.';

  @override
  String get errorGoEarly => 'පිටවීමට පැයකට පෙර සිට ගමන ඇරඹිය හැක.';

  @override
  String get errorGoFinishEarly => 'පිටවන වේලාවට පෙර ගමන අවසන් කළ නොහැක.';

  @override
  String get errorGoNobody => 'මෙම ගමන කිසිවෙක් වෙන්කර නැති නිසා ඇරඹිය නොහැක.';

  @override
  String get errorGoBlocked =>
      'වෑන් රථය හෝ රියදුරු තවම වෙනත් ගමනක සිටී, නැතහොත් තවදුරටත් පැදවීමට අවසර නැත.';

  @override
  String get errorGoChanged => 'මෙම ගමන වෙනස් වී ඇත. නැවත බලන්න.';

  @override
  String get earnTitle => 'ආදායම සහ ගෙවීම්';

  @override
  String earnNext(String day) {
    return 'ඊළඟ ගෙවීම, $day';
  }

  @override
  String earnTo(String bank, String digits) {
    return '$bank, අග $digits';
  }

  @override
  String get earnNoBank =>
      'ඔබේ බැංකු ගිණුම අනුමත කළ පසු පමණක් මුදල් යැවිය හැක.';

  @override
  String get earnWaiting => 'තවම ගෙවා නැති';

  @override
  String get earnWaitingHelp =>
      'ගමන අවසන් වී ගෙවීම් සමාගම අපට මුදල් එවූ පසු එය ගෙවීමට එක් වේ. මේ සඳහා දින 2ක් ගත විය හැක.';

  @override
  String get earnNoneWaiting => 'බලා සිටින ආදායමක් නැත.';

  @override
  String get earnEarlier => 'ගෙවීම්';

  @override
  String get earnNone => 'තවම ගෙවීම් නැත.';

  @override
  String get earnTrip => 'ගමන';

  @override
  String get earnVan => 'වෑන්';

  @override
  String get earnPaid => 'මගීන් ගෙවූ මුදල';

  @override
  String get earnCommission => 'කොමිස්';

  @override
  String get earnMoved => 'මාරු කළ මගීන්';

  @override
  String get earnBefore => 'ඉදිරියට ගෙනා මුදල';

  @override
  String get earnYouGet => 'ඔබට ලැබෙන';

  @override
  String get earnExpected => 'අපේක්ෂිත දිනය';

  @override
  String get earnDay => 'ගෙවීම් දිනය';

  @override
  String get earnAmount => 'මුදල';

  @override
  String get earnReference => 'යොමු අංකය';

  @override
  String get earnState => 'තත්ත්වය';

  @override
  String get earnStatement => 'ඔබේ ප්‍රකාශය';

  @override
  String get earnOpen => 'ප්‍රකාශය';

  @override
  String earnOf(String day) {
    return '$day ගෙවීම';
  }

  @override
  String get earnTrips => 'මෙම ගෙවීමේ ගමන්';

  @override
  String get earnTripOpen => 'ගමන අවසන් නැත';

  @override
  String get earnOnWay => 'කාඩ් මුදල් එමින් පවතී';

  @override
  String get earnReady => 'සූදානම්';

  @override
  String get payToApprove => 'අනුමැතිය බලාපොරොත්තුවෙන්';

  @override
  String get payNoAccount => 'බැංකු ගිණුමක් බලාපොරොත්තුවෙන්';

  @override
  String get paySent => 'බැංකුවට යවා ඇත';

  @override
  String get payDone => 'ඔබේ බැංකුවේ';

  @override
  String get payReturned => 'බැංකුව ආපසු එවා ඇත';

  @override
  String get payOnHold => 'රඳවා ඇත';

  @override
  String payHeldNote(String day) {
    return 'ඔබේ ගෙවීම් $day සිට රඳවා ඇත. අපි පළමුව යමක් පරීක්ෂා කර ඔබව සම්බන්ධ කර ගනිමු. ඔබේ ඉපැයීම් ආරක්ෂිතයි.';
  }

  @override
  String get payNextTime => 'ඊළඟ ගෙවීමට යයි';

  @override
  String get payNothing => 'ගෙවීමට කිසිවක් නැත';

  @override
  String get errorPayoutNone => 'මෙම ගෙවීම නොපවතී.';

  @override
  String get earnLeaves => 'පිටත්වීම';

  @override
  String get cashHow => 'ඔබ ගෙවීමට කැමති කෙසේද?';

  @override
  String get cashOnline => 'දැන් අන්තර්ජාලයෙන් ගෙවන්න';

  @override
  String get cashDriver => 'රියදුරුට මුදලින්';

  @override
  String cashWhen(String amount) {
    return 'නගින විට $amount ගෙවන්න';
  }

  @override
  String get cashSame => 'කාඩ්පතට සහ මුදලට මිල එකම වේ.';

  @override
  String get cashBook => 'මගේ ආසන වෙන් කරන්න';

  @override
  String get cashBookVan => 'මෙම වෑන් රථය වෙන් කරන්න';

  @override
  String get cashTick => 'වෙන් කිරීමට ඉහත කොටුව සලකුණු කරන්න';

  @override
  String cashBring(String amount) {
    return '$amount මුදලින් රැගෙන එන්න';
  }

  @override
  String get cashPaid => 'රියදුරුට ගෙවූ මුදල';

  @override
  String get cashLeft => 'තව ගෙවීමට ඇති මුදල';

  @override
  String cashReceipt(String reference) {
    return 'රිසිට්පත $reference';
  }

  @override
  String get cashFare => 'ගාස්තුව';

  @override
  String get cashNothing =>
      'ඔබ තවම රියදුරුට ගෙවා නැති නිසා ඔබ කිසිවක් ගෙවිය යුතු නැත.';

  @override
  String get cashCancel => 'වෙන්කිරීම අවලංගු කරන්න';

  @override
  String get cashSure => 'මෙම ගමන අවලංගු කරන්නද?';

  @override
  String get cashRefuse => 'එපා, මගේ ගමන අවලංගු කරන්න';

  @override
  String get cashNoTrip =>
      'කිසිදු ගමනක් මට ගැළපෙන්නේ නැත, වෙන්කිරීම අවලංගු කරන්න';

  @override
  String get cashSilent => 'ඔබ පිළිතුරු නොදුන්නොත්, ඔබේ වෙන්කිරීම අවලංගු වේ.';

  @override
  String get errorCashOff =>
      'මෙම ගමනට තවදුරටත් මුදලින් ගෙවිය නොහැක. අන්තර්ජාලයෙන් ගෙවන්න.';

  @override
  String get errorCashMany =>
      'ඔබට දැනටමත් මුදලින් ගෙවන වෙන්කිරීම් 3ක් ඇත. මෙය අන්තර්ජාලයෙන් ගෙවන්න.';

  @override
  String get cashTitle => 'මගීන්ගෙන් මුදල්';

  @override
  String get cashFrom => 'මගියාගෙන් මුදල්';

  @override
  String get cashDue => 'එකතු කළ යුතු මුදල';

  @override
  String get cashField => 'ඔබට ලැබුණු මුදල, LKR';

  @override
  String get cashNow => 'දැන් ලැබුණු මුදල';

  @override
  String get cashDone => 'එකතු කළ මුදල';

  @override
  String get cashOpen => 'තව එකතු කළ යුතු මුදල';

  @override
  String get cashHelp =>
      'මගියාට SMS මගින් රිසිට්පතක් ලැබේ. මෙම මුදල ඔබ ළඟ ඇති බව සමාගමට පෙනේ. එහි කොමිස් මුදල සමාගමේ ඊළඟ ගෙවීමෙන් අඩු කෙරේ.';

  @override
  String cashGot(String amount) {
    return 'මට $amount ලැබුණා';
  }

  @override
  String get cashLater => 'ගමන ආරම්භ වූ පසු මුදල් සටහන් කළ හැක.';

  @override
  String get errorCashMuch => 'මෙය මෙම මගියා තව ගෙවිය යුතු මුදලට වඩා වැඩිය.';

  @override
  String get earnCash => 'දැනටමත් ඔබ ළඟ ඇති මුදල්';

  @override
  String get earnCashOpen => 'මුදල් තවම සටහන් කර නැත';

  @override
  String get boardAboard => 'නැගී ඇත';

  @override
  String get boardWaiting => 'බලා සිටී';

  @override
  String get boardMissed => 'පැමිණියේ නැත';

  @override
  String boardCount(String count, String total) {
    return '$total දෙනෙකුගෙන් $count දෙනෙක් නැගී ඇත';
  }

  @override
  String get boardScan => 'ටිකට් පත ස්කෑන් කරන්න';

  @override
  String get boardHold => 'මගියාගේ කේතය රාමුව තුළ තබන්න';

  @override
  String get boardType => 'ඒ වෙනුවට ටිකට් අංකය ටයිප් කරන්න';

  @override
  String get boardNumber => 'ටිකට් අංකය';

  @override
  String get boardCheck => 'ටිකට් පත පරීක්ෂා කරන්න';

  @override
  String get boardCamera =>
      'කැමරාව භාවිත කළ නොහැක. දුරකථනයේ සැකසීම් තුළ එයට අවසර දෙන්න, නැත්නම් අංකය ටයිප් කරන්න.';

  @override
  String get boardLater => 'ගමන ආරම්භ වූ පසු ටිකට් පරීක්ෂා කළ හැක.';

  @override
  String boardOff(String place) {
    return '$place හිදී බසී.';
  }

  @override
  String get boardPaid => 'ගාස්තුව අන්තර්ජාලයෙන් ගෙවා ඇත.';

  @override
  String get boardCash => 'ඔබට මුදලින් ගෙවයි.';

  @override
  String get boardNext => 'ඊළඟ ටිකට් පත ස්කෑන් කරන්න';

  @override
  String get boardBack => 'ලැයිස්තුවට ආපසු';

  @override
  String get boardNo => 'නග්ගන්න එපා';

  @override
  String boardUsed(String time) {
    return 'මෙම ටිකට් පත $time ට දැනටමත් භාවිත කර ඇත. මගියාගේම ටිකට් පත විවෘත කරන ලෙස කියන්න.';
  }

  @override
  String get boardOther => 'මෙම ටිකට් පත වෙනත් ගමනකටයි.';

  @override
  String get boardEnded =>
      'මෙම ටිකට් පත තවදුරටත් වලංගු නැත. යෙදුමේ ටිකට් පත නැවත විවෘත කරන ලෙස මගියාට කියන්න.';

  @override
  String get boardUnknown => 'මෙය අපගේ ටිකට් පතක් නොවේ.';

  @override
  String get boardAgain => 'නැවත ස්කෑන් කරන්න';

  @override
  String get boardSomeone => 'මගියෙක් පැමිණියේ නැත';

  @override
  String get boardWho => 'පැමිණියේ නැත්තේ කවුද?';

  @override
  String get boardMissedHelp =>
      'මගියාට පණිවිඩයක් ලැබේ. ගෙවූ අයට කිසිවක් ආපසු නොලැබේ. මුදලින් ගෙවීමට සිටි අය කිසිවක් නොගෙවයි, සමාගමට ආදායමක්ද නැත.';

  @override
  String get boardNoneLeft => 'සියලුදෙනා නැගී ඇත.';

  @override
  String get errorOnBoard => 'මෙම වෙන්කිරීමේ කෙනෙක් දැනටමත් නැගී ඇත.';

  @override
  String get errorCashTaken => 'මෙම මගියාගෙන් දැනටමත් මුදල් ගෙන ඇත.';

  @override
  String get trackShow => 'වෑන් රථය බලන්න';

  @override
  String get trackTitle => 'ඔබේ වෑන් රථය එමින් සිටී';

  @override
  String get trackWaiting =>
      'ගමන තවම ආරම්භ වී නැත. රියදුරු ආරම්භ කළ විට වෑන් රථය මෙහි පෙනේ.';

  @override
  String get trackNoPlace =>
      'ගමන ආරම්භ වී ඇත. වෑන් රථයේ ස්ථානය එනතුරු බලා සිටිමු.';

  @override
  String get trackEnded => 'මෙම ගමන අවසන් වී ඇත.';

  @override
  String trackSeconds(String seconds) {
    return 'තත්පර $secondsකට පෙර යාවත්කාලීන විය';
  }

  @override
  String trackMinutes(String minutes) {
    return 'මිනිත්තු $minutesකට පෙර යාවත්කාලීන විය';
  }

  @override
  String trackArrives(String place) {
    return '$place වෙත ළඟා වන වේලාව';
  }

  @override
  String trackLate(String minutes) {
    return 'මිනිත්තු $minutesක් ප්‍රමාදයි';
  }

  @override
  String get trackOnTime => 'නියමිත වේලාවට';

  @override
  String get trackEstimate =>
      'කාලසටහන සහ වෑන් රථය දැන් සිටින තැන අනුව ඇස්තමේන්තුවකි. රේඛාව නියම මාර්ගය නොවේ.';

  @override
  String trackMap(String from, String to) {
    return '$from සිට $to දක්වා මාර්ගයේ සිතියම';
  }

  @override
  String get shareFamily => 'මගේ ගමන පවුලේ අය සමඟ බෙදාගන්න';

  @override
  String get shareTripHelp =>
      'සබැඳිය ඇති ඕනෑම කෙනෙකුට ගමන අවසන් වන තුරු වෑන් රථය සහ මාර්ගය පෙනේ. ඔබේ නම, දුරකථනය හෝ ගෙවීම නොපෙනේ.';

  @override
  String get shareTripStart => 'සබැඳියක් සාදන්න';

  @override
  String get shareTripSend => 'සබැඳිය යවන්න';

  @override
  String get shareTripCopy => 'සබැඳිය පිටපත් කරන්න';

  @override
  String get shareTripCopied => 'පිටපත් කළා';

  @override
  String get shareTripStop => 'බෙදාගැනීම නවත්වන්න';

  @override
  String get followGone => 'මෙම සබැඳිය තවදුරටත් ක්‍රියා නොකරයි.';

  @override
  String get followTitle => 'ඔබ සමඟ බෙදාගත් ගමනක්';

  @override
  String get gpsTitle => 'මෙම ගමනේදී ඔබේ ස්ථානය බෙදාගන්න';

  @override
  String get gpsWhy => 'වෑන් රථය කොහේදැයි ඔබේ මගීන්ට පෙනේ.';

  @override
  String get gpsStarts => 'ඔබ ගමන ආරම්භ කරන විට ආරම්භ වේ';

  @override
  String get gpsStops => 'ඔබ ගමන අවසන් කරන විට නවතී';

  @override
  String get gpsNever => 'ගමන් අතර කිසි විටෙක ක්‍රියා නොකරයි';

  @override
  String get gpsAllow => 'අවසර දී ගමන අරඹන්න';

  @override
  String get gpsWithout => 'ස්ථානය නොමැතිව අරඹන්න';

  @override
  String get gpsOn => 'ඔබේ ස්ථානය බෙදාගනිමින්';

  @override
  String get gpsOff => 'ඔබේ මගීන්ට වෑන් රථය නොපෙනේ.';

  @override
  String get gpsTurnOn => 'ස්ථානය සක්‍රිය කරන්න';

  @override
  String get goDirections => 'සිතියමේ මාර්ගය විවෘත කරන්න';

  @override
  String get alertsTitle => 'දැනුම්දීම්';

  @override
  String alertsNew(String count) {
    return 'අලුත් $count';
  }

  @override
  String get alertsNone => 'තවම දැනුම්දීම් නැත. ඔබේ ගමන් ගැන පුවත් මෙහි පෙනේ.';

  @override
  String get alertsUnread => 'අලුත්';

  @override
  String get alertsNow => 'දැන්';

  @override
  String alertsMinutes(String count) {
    return 'මිනි $count';
  }

  @override
  String alertsHours(String count) {
    return 'පැය $count';
  }

  @override
  String get alertsShort => 'දැනුම්දීම්';

  @override
  String get helpTitle => 'උදව්';

  @override
  String get helpEmergency => 'හදිසි අවස්ථාව';

  @override
  String get helpEmergencyHelp =>
      'පොලීසියට හෝ ගිලන් රථයට අමතා අපේ කණ්ඩායමටත් දන්වන්න';

  @override
  String get helpPolice => 'පොලීසියට අමතන්න, 119';

  @override
  String get helpAmbulance => 'ගිලන් රථයක් අමතන්න, 1990';

  @override
  String get helpAlertOnly => 'ඇමතුමක් නොගෙන අපේ කණ්ඩායමට දන්වන්න';

  @override
  String get helpCallFirst =>
      'අනතුරකදී සැමවිටම පළමුව අමතන්න. අපේ කණ්ඩායම පොලීසියට හෝ ගිලන් රථයට ආදේශකයක් නොවේ.';

  @override
  String get helpAlerted => 'ඔබේ දැනුම්දීම අපේ කණ්ඩායමට ලැබුණා.';

  @override
  String get helpAlertFailed =>
      'ඔබේ දැනුම්දීම අපේ කණ්ඩායමට ලැබුණේ නැත. කරුණාකර අමතන්න.';

  @override
  String get helpAbout => 'ඒ කුමක් ගැනද?';

  @override
  String get helpWrite => 'අපට ලියන්න';

  @override
  String get helpYours => 'ඔබේ පණිවිඩ';

  @override
  String get helpWhichTrip => 'කුමන ගමනද?';

  @override
  String get helpNoTrip => 'මගේ ගමන් කිසිවක් නොවේ';

  @override
  String get helpText => 'සිදු වූයේ කුමක්ද?';

  @override
  String get helpSend => 'යවන්න';

  @override
  String get helpAnswer => 'නැවත ලියන්න';

  @override
  String get helpTeam => 'අපේ කණ්ඩායම';

  @override
  String get helpYou => 'ඔබ';

  @override
  String get helpWaiting => 'අපි පිළිතුරු දෙන්නෙමු';

  @override
  String get helpAnswered => 'පිළිතුරු දුන්නා';

  @override
  String get helpClosed => 'අවසන්';

  @override
  String get helpClosedHelp =>
      'මේ සංවාදය අවසන්. තවත් උදව් අවශ්‍ය නම් අලුත් පණිවිඩයක් ලියන්න.';

  @override
  String get helpProblem => 'ගැටලුවක් දැනුම් දෙන්න';

  @override
  String get helpProblemHelp => 'ඔබේ සමාගමට සහ අපේ කණ්ඩායමට වහාම දන්වනු ලැබේ.';

  @override
  String get helpMore => 'හැකි නම් යමක් එක් කරන්න';

  @override
  String get helpGet => 'උදව් ලබා ගන්න';

  @override
  String get topicEmergency => 'හදිසි අවස්ථාව';

  @override
  String get topicBooking => 'මගේ වෙන්කිරීම';

  @override
  String get topicPayment => 'ගෙවීමක් හෝ මුදල් ආපසු ගැනීමක්';

  @override
  String get topicDriver => 'රියදුරෙක් හෝ වාහනයක්';

  @override
  String get topicLost => 'වෑන් එකේ අමතක වූ දෙයක්';

  @override
  String get topicOther => 'වෙනත් දෙයක්';

  @override
  String get topicBreakdown => 'වෑන් එක කැඩුණා';

  @override
  String get topicLate => 'අපි ප්‍රමාද වෙනවා';

  @override
  String get topicMissed => 'මගියා ආවේ නැත';

  @override
  String get topicRoad => 'පාර වසා ඇත';

  @override
  String get topicCannotDrive => 'මට මේ ගමන පැදවිය නොහැක';

  @override
  String get errorTooManyOpen =>
      'අපි ඔබේ අනෙක් පණිවිඩවලට පිළිතුරු දෙන තෙක් රැඳී සිටින්න.';

  @override
  String get refundComplaint => 'ඔබේ පැමිණිල්ලෙන් පසු තීරණය කළා';

  @override
  String get refundTeam => 'අපේ කණ්ඩායම වෙන්කිරීම අවලංගු කළා';

  @override
  String earnComplaints(String amount) {
    return 'පැමිණිල්ලකින් පසු $amount ආපසු ගියා';
  }

  @override
  String get vanRateTitle => 'ඔබේ ගමන කොහොමද?';

  @override
  String get vanRateStars => 'තරු';

  @override
  String get vanRateStar1 => 'ඉතා නරකයි';

  @override
  String get vanRateStar2 => 'නරකයි';

  @override
  String get vanRateStar3 => 'සාමාන්‍යයි';

  @override
  String get vanRateStar4 => 'හොඳයි';

  @override
  String get vanRateStar5 => 'විශිෂ්ටයි';

  @override
  String get vanRateGood => 'හොඳ දේ මොනවාද?';

  @override
  String get vanRateOnTime => 'වේලාවට';

  @override
  String get vanRateCleanVan => 'පිරිසිදු වෑන් රථය';

  @override
  String get vanRateSafeDriving => 'ආරක්ෂිත ධාවනය';

  @override
  String get vanRateHelpfulDriver => 'උදව් කරන රියදුරු';

  @override
  String get vanRateMore => 'අනෙක් අයට තව කියන්න (අනිවාර්ය නොවේ)';

  @override
  String get vanRatePublic =>
      'මෙය ඔබේ මුල් නම සමඟ ඕනෑම කෙනෙකුට කියවිය හැක. පසුව වෙනස් කළ නොහැක.';

  @override
  String get vanRateSend => 'ඇගයීම යවන්න';

  @override
  String get vanRateThis => 'මෙම ගමන අගයන්න';

  @override
  String get vanRateThanks => 'ඔබේ ඇගයීමට ස්තුතියි.';

  @override
  String get vanRateOver => 'මෙම ගමන තවදුරටත් ඇගයිය නොහැක.';

  @override
  String get vanRateNotYet => 'ගමන අවසන් වූ පසු ඇගයිය හැක.';

  @override
  String vanRateOf5(String stars) {
    return 'තරු 5න් $stars';
  }

  @override
  String vanRateNew(String company) {
    return '$company, නව හිමිකරු';
  }

  @override
  String vanRateTrips(String average, String count) {
    return 'ඇගයීම $average, ගමන් $countකින්';
  }

  @override
  String vanRateTrip(String average) {
    return 'ඇගයීම $average, ගමන් 1කින්';
  }

  @override
  String get vanRateSay => 'මගීන් කියන දේ';

  @override
  String get vanRateNone => 'තවම කිසිවෙකු මෙම සමාගම අගයා නැත.';

  @override
  String get vanRateSomebody => 'මගියෙක්';

  @override
  String companyStep(String step) {
    return 'පියවර $step / 3';
  }

  @override
  String get companyNextVan => 'ඊළඟට: ඔබේ වෑන් රථය';

  @override
  String get companyNextBank => 'ඊළඟට: ඔබේ බැංකු ගිණුම';

  @override
  String get companySee => 'මගේ ලියාපදිංචිය බලන්න';

  @override
  String get companyReady =>
      'ඔබේ ලේඛන සහ වෑන් රථය අනුමත වූ පසු ගමන් විකිණිය හැක. බැංකු ගිණුම අනුමත වූ පසු ගෙවීම් ආරම්භ වේ.';

  @override
  String companyMe(String name) {
    return '$name (ඔබ) මෙම වෑන් රථය පදවයි';
  }

  @override
  String get companyIDriveThis => 'මම මෙම වෑන් රථය පදවමි';

  @override
  String get companyOnWebsite =>
      'තවත් රියදුරන්, ආසන සැලැස්ම සහ දෛනික සේවා සමාගම් වෙබ් අඩවියේ ඇත.';

  @override
  String get companySell => 'ගමනක් විකුණන්න';

  @override
  String get companyPutOnSale => 'විකිණීමට දමන්න';

  @override
  String get companyOnSale => 'ගමන විකිණීමට ඇත.';

  @override
  String get companySeatPays => 'මගියා ආසනයකට ගෙවන මුදල';

  @override
  String get companySeatGet => 'ආසනයකට ඔබට ලැබෙන මුදල';

  @override
  String get companyVanGet => 'සම්පූර්ණ වෑන් රථයට ඔබට ලැබෙන මුදල';

  @override
  String get companyNewHire => 'නව සම්පූර්ණ වෑන් ඉල්ලීමක්';

  @override
  String companyFew(String sold, String count) {
    return 'ආසන $countන් විකිණී ඇත්තේ $soldක් පමණි';
  }

  @override
  String get companyRunOrMove => 'ගමන යන්න, නැතහොත් මගීන් මාරු කරන්න';

  @override
  String get companyNoMinimum => 'ඔබට තවමත් මෙම ගමන යා හැක. අවම ගණනක් නැත.';

  @override
  String get companyMoveSure =>
      'මෙම මගීන් දැන් මාරු කරන්නද? මෙය ආපසු හැරවිය නොහැක.';

  @override
  String get companyIfNeeded => 'ඔබේ වෑන් රථයට අවශ්‍ය නම්';

  @override
  String get genderTitle => 'කාන්තාවක්ද, පිරිමියෙක්ද?';

  @override
  String get genderWoman => 'කාන්තාවක්';

  @override
  String get genderMan => 'පිරිමියෙක්';

  @override
  String get genderNone => 'කියන්න කැමති නැත';

  @override
  String get errorGender => 'එකක් තෝරන්න.';

  @override
  String get hireWomen => 'කාන්තාවන් කී දෙනෙක්ද (හිස්ව තැබිය හැක)';

  @override
  String get hireMen => 'පිරිමින් කී දෙනෙක්ද (හිස්ව තැබිය හැක)';

  @override
  String get errorGroup =>
      'කාන්තාවන් සහ පිරිමින් එකතුව මගීන් ගණනට වඩා වැඩි විය නොහැක.';

  @override
  String get privWomen => 'කාන්තාවන්';

  @override
  String get privMen => 'පිරිමින්';

  @override
  String get privNotStated => 'සඳහන් කර නැත';

  @override
  String get privSeats => 'වෙන් කළ ආසන';

  @override
  String get privBookings => 'වෙන්කිරීම්';

  @override
  String get privHidden => 'තවම නිකුත් කර නැත';

  @override
  String get privWaits =>
      'නම්, දුරකථන අංක සහ ස්ථාන අපේ කණ්ඩායම නිකුත් කරන තුරු සඟවා ඇත.';

  @override
  String privFrom(String time) {
    return 'නම්, දුරකථන අංක සහ ස්ථාන $time සිට ඔබට පෙනේ.';
  }

  @override
  String get changeLink => 'මාරු කරන්න, රඳවන්න හෝ අවලංගු කරන්න';

  @override
  String get changeTitle => 'මෙම වෙන්කිරීම වෙනස් කරන්න';

  @override
  String get changeMove => 'මගේ ආසන මාරු කරන්න';

  @override
  String get changeMoveHelp => 'වෙනත් දිනයක් හෝ හිස් ආසන ඇති වෙනත් වෑන් රථයක්';

  @override
  String get changeHold => 'මගේ ටිකට් පත රඳවන්න';

  @override
  String get changeHoldHelp => 'දැන් ටෝකනයක් ගෙන නව දිනයක් පසුව තෝරන්න';

  @override
  String get changeCancel => 'අවලංගු කර මුදල් ආපසු ගන්න';

  @override
  String changeCancelHelp(String percent) {
    return 'දැන් $percent% ආපසු ලැබේ';
  }

  @override
  String changeMoveUntil(String time) {
    return '$time දක්වා ආසන මාරු කළ හැක.';
  }

  @override
  String changeHoldUntil(String time) {
    return '$time දක්වා ටිකට් පත රඳවා තැබිය හැක.';
  }

  @override
  String changeEnded(String time) {
    return '$time ට අවසන් විය';
  }

  @override
  String get changeOff => 'දැනට කළ නොහැක';

  @override
  String get changeDate => 'නව දිනය';

  @override
  String get changeAnyDate => 'සියලු දින පෙන්වන්න';

  @override
  String changeVans(String count) {
    return '$count දෙනෙකුට ඉඩ ඇති වෑන් රථ';
  }

  @override
  String get changeNone =>
      'ප්‍රමාණවත් හිස් ආසන ඇති වෑන් රථයක් නැත. වෙනත් දිනයක් උත්සාහ කරන්න.';

  @override
  String changeNewPrice(String count) {
    return 'නව වෑන් රථයේ ආසන: $count';
  }

  @override
  String get changeTokenValue => 'ඔබේ ටෝකනයේ වටිනාකම';

  @override
  String get changeGone =>
      'ඔබේ පැරණි ආසන නැවත විකිණීමට යන අතර පැරණි ටිකට් පත් වලංගු නොවේ.';

  @override
  String get changeSeats =>
      'ඔබේ ආසන ඔබ වෙනුවෙන් තෝරනු ලැබේ. ඒවා නව ටිකට් පතේ පෙනේ.';

  @override
  String changeCap(String percent) {
    return 'පසුව නව වෙන්කිරීම අවලංගු කළහොත් උපරිම $percent% ක් ආපසු ලැබේ.';
  }

  @override
  String get changeDo => 'මගේ ආසන මාරු කරන්න';

  @override
  String changePay(String amount) {
    return '$amount ගෙවා මාරු කරන්න';
  }

  @override
  String get changeUse => 'මගේ ටෝකනයෙන් වෙන් කරන්න';

  @override
  String changeUsePay(String amount) {
    return '$amount ගෙවා වෙන් කරන්න';
  }

  @override
  String get changeDone => 'ඔබේ ආසන මාරු කළා';

  @override
  String changeNew(String reference) {
    return 'ඔබේ ආසන $reference වෙන්කිරීමට මාරු කළා.';
  }

  @override
  String get changeNewShow => 'නව වෙන්කිරීම පෙන්වන්න';

  @override
  String get changeCredit => 'දැනටමත් ගෙවා ඇත';

  @override
  String get changeKeepOld => 'ඔබ ගෙවන තුරු පැරණි ආසන ඔබේමයි.';

  @override
  String get holdWhat => 'සිදුවන දේ';

  @override
  String get holdStep1 => 'ඔබට ටෝකන අංකයක් ලැබේ';

  @override
  String get holdStep1Help => 'ඔබේ ආසන නැවත විකිණීමට යයි';

  @override
  String get holdStep2 => 'ඔබ පසුව නව දිනයක් තෝරයි';

  @override
  String get holdStep2Help => 'මෙම මාර්ගයේ හිස් ආසන ඇති ඕනෑම වෑන් රථයක්';

  @override
  String get holdStep3 => 'ඔබ ටෝකනය ඇතුළත් කරයි';

  @override
  String get holdStep3Help => 'එය ඔබේ ආසන සඳහා ගෙවයි';

  @override
  String holdTerms(String months) {
    return 'ටෝකනය මාස $months ක් වලංගුයි. නව ගමන මිල වැඩි නම් ඉතිරිය ඔබ ගෙවයි. අඩු නම් ඉතිරිය අපි ආපසු එවමු.';
  }

  @override
  String get holdNumber => 'ඔබේ ටෝකන අංකය';

  @override
  String get holdCopy => 'අංකය පිටපත් කරන්න';

  @override
  String get holdCopied => 'පිටපත් කළා';

  @override
  String get holdStatus => 'තත්ත්වය';

  @override
  String get holdHeld => 'රඳවා ඇත';

  @override
  String get holdUsed => 'භාවිත කළා';

  @override
  String get holdRefunded => 'මුදල් ආපසු දුන්නා';

  @override
  String get holdExpired => 'කාලය ඉකුත් විය';

  @override
  String get holdUntil => 'වලංගු දිනය';

  @override
  String get holdRoute => 'මාර්ගය';

  @override
  String get holdSeats => 'ආසන';

  @override
  String get holdValue => 'වටිනාකම';

  @override
  String get holdOnce =>
      'අංකය SMS මගින් ද එවමු. එය ක්‍රියා කරන්නේ එක් වරක් සහ ඔබේ ගිණුමෙන් පමණි.';

  @override
  String get holdChoose => 'නව දිනයක් තෝරන්න';

  @override
  String get holdExpiredHelp => 'දැන් කළ හැකි දේ අපේ කණ්ඩායමෙන් අසන්න.';

  @override
  String get holdMine => 'රඳවා ඇති ටිකට් පත්';

  @override
  String get holdUseLink => 'ටිකට් ටෝකනයක් භාවිත කරන්න';

  @override
  String get holdUseTitle => 'මගේ ටෝකනය භාවිත කරන්න';

  @override
  String get holdEnter => 'ටෝකන අංකය';

  @override
  String get holdFind => 'වෑන් රථ සොයන්න';

  @override
  String get holdShow => 'ටෝකනය පෙන්වන්න';

  @override
  String get refundDifference => 'නව ගමනේ මිල අඩුයි';

  @override
  String get refundToken => 'රඳවා තැබූ ටිකට් පතේ මුදල් ගෙවා දැමුවා';

  @override
  String get errorChangeLate =>
      'මෙම ටිකට් පත මාරු කිරීමට හෝ රඳවීමට ප්‍රමාද වැඩියි.';

  @override
  String get errorChangeOff => 'මෙය දැනට කළ නොහැක.';

  @override
  String get errorChangePrice => 'මිල වෙනස් වී ඇත. නැවත බලන්න.';

  @override
  String get errorToken => 'මෙම ටෝකනය ඔබේ ගිණුමේ නැත.';

  @override
  String get errorTokenUsed => 'මෙම ටෝකනය දැනටමත් භාවිත කර ඇත.';

  @override
  String get errorTokenOver => 'මෙම ටෝකනය තවදුරටත් වලංගු නැත.';

  @override
  String get mineMoved => 'මාරු කළා';

  @override
  String get nicNumber => 'ජාතික හැඳුනුම්පත් (NIC) අංකය';

  @override
  String get nicHelp =>
      'මෙය හිස්ව තැබිය හැක. ඔබ වෙනත් දුරකථනයකින් ඇමතූ විට මෙම අංකයෙන් අපේ කණ්ඩායමට ඔබේ වෙන්කිරීම් සොයාගත හැක. අපි එය සංකේතනය කර ගබඩා කරන අතර අවසාන අකුරු පමණක් පෙන්වමු.';

  @override
  String nicSaved(String ending) {
    return 'සුරකින ලදි, අවසානය $ending';
  }

  @override
  String get nicSave => 'NIC අංකය සුරකින්න';

  @override
  String get nicRemove => 'NIC අංකය ඉවත් කරන්න';

  @override
  String get nicWrong => 'මෙය ශ්‍රී ලංකා හැඳුනුම්පත් අංකයක් නොවේ.';

  @override
  String get fileOpen => 'සම්පූර්ණ ප්‍රමාණයෙන් විවෘත කරන්න';

  @override
  String get fileFailed => 'ගොනුව පෙන්විය නොහැක.';

  @override
  String get ownDashboard => 'මුල් පුවරුව';

  @override
  String get ownRegistration => 'මගේ ලියාපදිංචිය';

  @override
  String get ownBank => 'බැංකු ගිණුම';

  @override
  String get ownVehicles => 'වාහන';

  @override
  String get ownDrivers => 'රියදුරන්';

  @override
  String ownHello(String name) {
    return 'ආයුබෝවන්, $name';
  }

  @override
  String get ownTodo => 'අද ඔබ කළ යුතු දේ';

  @override
  String get ownTodoNone => 'ඔබ වෙනුවෙන් කිසිවක් නැත.';

  @override
  String get ownTodoStart => 'ඔබේ සමාගම හෝ වෑන් රථය ලියාපදිංචි කරන්න';

  @override
  String get ownTodoCompany => 'ඔබේ ලියාපදිංචිය සම්පූර්ණ කරන්න';

  @override
  String get ownTodoBank => 'ඔබේ ආදායමට බැංකු ගිණුමක් එක් කරන්න';

  @override
  String get ownTodoFirstVehicle => 'ඔබේ පළමු වාහනය එක් කරන්න';

  @override
  String ownTodoVehicle(String vehicle) {
    return '$vehicle: සම්පූර්ණ කර පරීක්ෂාවට යවන්න';
  }

  @override
  String ownTodoPaper(String vehicle, String paper, String date) {
    return '$vehicle: $paper $date දින අවසන් වේ';
  }

  @override
  String ownTodoDriver(String vehicle) {
    return '$vehicle සඳහා රියදුරෙකු නැත';
  }

  @override
  String get ownOpen => 'විවෘත කරන්න';

  @override
  String get ownRegisterTitle => 'ඔබේ සමාගම හෝ වෑන් රථය ලියාපදිංචි කරන්න';

  @override
  String get ownDetails => 'ඔබේ විස්තර';

  @override
  String get ownWho => 'වාහන අයිති කාටද?';

  @override
  String get ownPrivate => 'මම, පුද්ගලයෙකු ලෙස';

  @override
  String get ownBusiness => 'ලියාපදිංචි ව්‍යාපාරයක්';

  @override
  String get ownNameHint => 'හැඳුනුම්පතේ ඇති සම්පූර්ණ නම';

  @override
  String get ownBusinessName => 'ව්‍යාපාරයේ නම';

  @override
  String get ownBusinessNumber => 'ව්‍යාපාර ලියාපදිංචි අංකය';

  @override
  String get ownIdentityNumber => 'හැඳුනුම්පත් අංකය';

  @override
  String get ownAddress => 'ලිපිනය';

  @override
  String get ownTown => 'නගරය';

  @override
  String get ownPhone => 'දුරකථනය';

  @override
  String get ownPapers => 'අපට අවශ්‍ය ලේඛන';

  @override
  String get docIdentityFront => 'හැඳුනුම්පත, ඉදිරිපස';

  @override
  String get docIdentityBack => 'හැඳුනුම්පත, පසුපස';

  @override
  String get docBusiness => 'ව්‍යාපාර ලියාපදිංචිය';

  @override
  String get docAddress => 'ලිපිනය සනාථ කිරීම, මාස 3කට නොවැඩි';

  @override
  String get docBankProof => 'බැංකු පොත හෝ ප්‍රකාශය';

  @override
  String get ownOneAccount => 'එක් සමාගම් ගිණුමක්';

  @override
  String get ownOneAccountHelp =>
      'ඔබ සතු සියලු වෑන් රථ එක් කරන්න. සෑම වෑන් රථයකටම රියදුරෙක්, පිවිසුමක් සහ කාලසටහනක් ඇත. සියලු ආදායම එක් සමාගම් බැංකු ගිණුමකට යයි.';

  @override
  String get ownChecking =>
      'අපි ඔබේ ලියාපදිංචිය පරීක්ෂා කරනවා. මේ අතර වෑන් රථ සහ රියදුරන් එක් කළ හැක.';

  @override
  String get ownFromUs => 'අපෙන් පණිවිඩයක්';

  @override
  String get ownBankTitle => 'ඔබේ ආදායම යවන තැන';

  @override
  String get ownBankName => 'බැංකුව';

  @override
  String get ownBankChoose => 'බැංකුව තෝරන්න';

  @override
  String get ownBranch => 'ශාඛාව';

  @override
  String get ownBranchCode => 'ශාඛා කේතය, ඉලක්කම් 3';

  @override
  String get ownAccountNumber => 'ගිණුම් අංකය';

  @override
  String get ownHolder => 'ගිණුමේ නම';

  @override
  String get ownHolderHint => 'ගිණුම ඔබේ නමින් හෝ සමාගමේ නමින් විය යුතුය.';

  @override
  String get ownPayouts => 'ගෙවීම්';

  @override
  String get ownPayoutsHelp =>
      'අනුමත නොවූ ගිණුමකට මුදල් යවන්නේ නැත. ගමන් සමඟ ගෙවීම් ආරම්භ වේ.';

  @override
  String get ownBankChange => 'පසුව වෙනස් කළොත්';

  @override
  String get ownBankChangeHelp =>
      'අපි ඔබට SMS එකක් යවා අලුත් ගිණුම පරීක්ෂා කරනවා. එතෙක් ගෙවීම් පරණ ගිණුමට යයි.';

  @override
  String ownBankEnding(String bank, String digits) {
    return '$bank, අවසන් ඉලක්කම් $digits';
  }

  @override
  String get ownVehicleAdd => 'වාහනයක් එක් කරන්න';

  @override
  String get ownVehicleNone => 'තවම වාහන නැත.';

  @override
  String ownSeatsVerified(String count) {
    return 'තහවුරු කළ ආසන $count';
  }

  @override
  String get ownSeatsNotVerified => 'ආසන තවම තහවුරු කර නැත';

  @override
  String ownDriverIs(String name) {
    return 'රියදුරු: $name';
  }

  @override
  String get ownNoDriver => 'තවම රියදුරෙකු නැත';

  @override
  String get ownBrand => 'වෙළඳ නාමය';

  @override
  String get ownModel => 'මාදිලිය';

  @override
  String get ownVariant => 'මාදිලි කේතය';

  @override
  String get ownChoose => 'තෝරන්න';

  @override
  String get ownYear => 'වර්ෂය';

  @override
  String get ownPlate => 'ලියාපදිංචි අංකය';

  @override
  String get ownSeats => 'ලියාපදිංචියේ මගී ආසන';

  @override
  String get ownSeatsHint =>
      'රියදුරු ගණන් නොගන්න. මාදිලියෙන් ආසන නොදන්නා නිසා අපි ලියාපදිංචියෙන් කියවනවා.';

  @override
  String get ownAc => 'වායුසමනය කළ';

  @override
  String get ownLuggage => 'තැබිය හැකි විශාල බෑග්';

  @override
  String get ownColour => 'පාට';

  @override
  String get ownFeatures => 'පහසුකම්';

  @override
  String get ownEdit => 'විස්තර සංස්කරණය';

  @override
  String get ownCancel => 'අවලංගු කරන්න';

  @override
  String get ownVehicleDetails => 'විස්තර';

  @override
  String get ownWhoDrives => 'මෙම වෑන් රථය පදවන්නේ කවුද?';

  @override
  String ownMainDriver(String date) {
    return '$date සිට ප්‍රධාන රියදුරු';
  }

  @override
  String ownBackupDriver(String date) {
    return '$date සිට අතිරේක රියදුරු';
  }

  @override
  String ownFromDate(String date) {
    return '$date සිට';
  }

  @override
  String get ownEarlierDrivers => 'පෙර රියදුරන්';

  @override
  String ownDates(String from, String until) {
    return '$from සිට $until දක්වා';
  }

  @override
  String get ownDriver => 'රියදුරු';

  @override
  String get ownFirstDay => 'සිට';

  @override
  String get ownSetMain => 'ප්‍රධාන රියදුරු කරන්න';

  @override
  String get ownSetBackup => 'අතිරේක රියදුරු ලෙස එක් කරන්න';

  @override
  String get ownEnd => 'අවසන් කරන්න';

  @override
  String get ownAddDriverFirst => 'පළමුව රියදුරෙකු එක් කරන්න.';

  @override
  String get ownVehiclePapers => 'ලේඛන';

  @override
  String get docRegistration => 'වාහන ලියාපදිංචිය';

  @override
  String get docInsurance => 'රක්ෂණය';

  @override
  String get docRevenue => 'ආදායම් බලපත්‍රය';

  @override
  String get docFitness => 'යෝග්‍යතා සහතිකය';

  @override
  String get docPermit => 'මගී බලපත්‍රය';

  @override
  String get ownPhotos => 'ඡායාරූප';

  @override
  String get viewFront => 'ඉදිරිපස';

  @override
  String get viewBack => 'පසුපස';

  @override
  String get viewLeft => 'වම් පැත්ත';

  @override
  String get viewRight => 'දකුණු පැත්ත';

  @override
  String get viewInsideFront => 'ඇතුළත, ඉදිරිපස';

  @override
  String get viewInsideSeats => 'ඇතුළත, ආසන';

  @override
  String get ownPassengerSeats => 'මගී ආසන';

  @override
  String get ownDeclared => 'ඔබ පැවසූ ගණන';

  @override
  String get ownOnRegistration => 'ලියාපදිංචියේ ඇති ගණන';

  @override
  String get ownConfirmed => 'අප තහවුරු කළ ගණන';

  @override
  String get ownNotYet => 'තවම නැත';

  @override
  String get ownSeatLimit => 'තහවුරු කළ ගණනට වඩා විකිණිය නොහැක.';

  @override
  String get ownLayout => 'ආසන සැලැස්ම';

  @override
  String get ownLayoutHelp => 'වෙනස් කිරීමට ආසනය තට්ටු කරන්න';

  @override
  String get ownLayoutMove => 'ආසන ගෙනයන්න';

  @override
  String get ownLayoutMoveHelp =>
      'ඉවත් කිරීමට ආසනයක් ද, තැබීමට හිස් තැනක් ද තට්ටු කරන්න.';

  @override
  String get ownLayoutDone => 'ගෙනයාම අවසන්';

  @override
  String get seatNormal => 'සාමාන්‍ය';

  @override
  String get seatLadies => 'කාන්තා';

  @override
  String get seatDriver => 'රියදුරු';

  @override
  String seatEmpty(String row, String column) {
    return 'හිස් තැන, පේළිය $row, ස්ථානය $column';
  }

  @override
  String seatName(String label, String kind) {
    return 'ආසනය $label, $kind';
  }

  @override
  String ownLayoutSum(String count, String ladies) {
    return 'විකිණීමට ආසන $count, කාන්තාවන්ට $ladies';
  }

  @override
  String get ownLayoutSave => 'සැලැස්ම සුරකින්න';

  @override
  String ownPhotosMissing(String count) {
    return 'ඡායාරූප $countක් තවම නැත.';
  }

  @override
  String get ownInUse => 'භාවිතයේ';

  @override
  String get ownNotInUse => 'ලබා ගත නොහැක';

  @override
  String get ownPause => 'දැනට භාවිතයෙන් ඉවත් කරන්න';

  @override
  String get ownUseAgain => 'නැවත භාවිත කරන්න';

  @override
  String get ownRetire => 'මම මෙම වාහනය විකුණුවා';

  @override
  String ownRetireSure(String vehicle) {
    return '$vehicle ඔබේ සමාගමෙන් ඉවත් කරනවාද? එහි ඉතිහාසය තබා ගනී.';
  }

  @override
  String get ownRemove => 'ඉවත් කරන්න';

  @override
  String get ownVehicleChecking =>
      'අපි මෙම වාහනය පරීක්ෂා කරනවා. ආසන තහවුරු කළ පසු ගමන් පළ කළ හැක.';

  @override
  String get ownRenewal => 'අලුත් ලේඛන පරීක්ෂා කරමින්';

  @override
  String get ownDriverList => 'සෑම වෑන් රථයකටම එක් රියදුරු ගිණුමක්';

  @override
  String get ownDriverNone => 'තවම රියදුරන් නැත.';

  @override
  String ownDriverYou(String name) {
    return '$name (ඔබ)';
  }

  @override
  String get ownVan => 'වෑන් රථය';

  @override
  String get ownLicence => 'බලපත්‍රය';

  @override
  String get ownState => 'තත්ත්වය';

  @override
  String get ownNone => 'නැත';

  @override
  String get ownInvited => 'ආරාධනා කළා';

  @override
  String get ownCanDrive => 'පැදවිය හැක';

  @override
  String get ownCannotDrive => 'තවම පැදවිය නොහැක';

  @override
  String get ownAway => 'නිවාඩු';

  @override
  String get ownLeft => 'සමාගමෙන් ඉවත් විය';

  @override
  String get ownDriverAdd => 'රියදුරෙකු එක් කරන්න';

  @override
  String get ownInvite => 'SMS මගින් ආරාධනාවක් යවන්න';

  @override
  String get ownInviteHelp =>
      'රියදුරු තම දුරකථනයෙන් පිවිස බලපත්‍රය යවයි. ඔවුන්ට ගමන් සහ මගීන් පෙනේ, සමාගමේ මුදල් නොවේ.';

  @override
  String get ownIDrive => 'මම රිය පදවනවා';

  @override
  String get ownIDriveHelp => 'ඔබේ අංකයෙන් ඔබව එක් කර බලපත්‍රය මෙතැනින් යවන්න.';

  @override
  String get ownLeaveAdd => 'නිවාඩු එක් කරන්න';

  @override
  String get ownLeaveFrom => 'පළමු දිනය';

  @override
  String get ownLeaveTo => 'අවසන් දිනය';

  @override
  String get ownDriverRemove => 'රියදුරු ඉවත් කරන්න';

  @override
  String ownDriverRemoveSure(String name) {
    return '$name ඉවත් කරනවාද? එවිට ඔවුන්ට වෙනත් සමාගමක වැඩ කළ හැක.';
  }

  @override
  String get ownManage => 'කළමනාකරණය';

  @override
  String get errorNeeded => 'මෙය පුරවන්න.';

  @override
  String get errorIdentity =>
      'ඉලක්කම් 12ක් හෝ ඉලක්කම් 9ක් සහ V හෝ X ඇතුළත් කරන්න.';

  @override
  String get errorDigits => 'ඉලක්කම් පමණක් ඇතුළත් කරන්න.';

  @override
  String get errorPlate => 'තහඩුවේ ඇති පරිදි ඇතුළත් කරන්න, උදා. PA-1234.';

  @override
  String get errorPlateUsed =>
      'මෙම වාහනය දැනටමත් ලියාපදිංචියි. එය ඔබේ නම් සහාය අමතන්න.';

  @override
  String get errorYear => '1950 සිට ලබන වසර දක්වා වසරක් ඇතුළත් කරන්න.';

  @override
  String get errorSeats => '1 සිට 60 දක්වා අංකයක් ඇතුළත් කරන්න.';

  @override
  String get errorDriverTaken =>
      'මෙම අංකය දැනටමත් මෙහි හෝ වෙනත් සමාගමක රියදුරෙකි.';

  @override
  String get errorDriverBusy =>
      'මෙම රියදුරු එම කාලයේ වෙනත් වාහනයක ප්‍රධාන රියදුරු ය.';

  @override
  String get errorDriverUnavailable => 'මෙම රියදුරු අත්හිටුවා හෝ ඉවත් වී ඇත.';

  @override
  String get errorDates => 'දින දෙක පරීක්ෂා කරන්න.';

  @override
  String get errorLeave => 'මෙම දිනවලින් සමහරක රියදුරු දැනටමත් නිවාඩු ය.';

  @override
  String get errorPicture =>
      'මෙම පින්තූරය කියවිය නොහැක. වෙනත් එකක් උත්සාහ කරන්න.';

  @override
  String get errorBankWaiting => 'අපි තවම ඔබේ අවසන් බැංකු ගිණුම පරීක්ෂා කරනවා.';

  @override
  String get errorCompanySuspended => 'මෙම සමාගම අත්හිටුවා ඇත. සහාය අමතන්න.';

  @override
  String get errorManySeats => 'මෙම වාහනයට අවසර ඇති ප්‍රමාණයට වඩා ආසන ඇත.';

  @override
  String get ownAddVans =>
      'ඔබ කාරයක් බෙදාගැනීමට ලියාපදිංචි වී ඇත. වෑන් ද ලබා දීමට, ඔබේ විස්තර සංස්කරණය කර ලිපිනය එක් කර එහි සාක්ෂිය යවන්න. ඉන්පසු අපි ඔබේ ලියාපදිංචිය නැවත පරීක්ෂා කරමු.';

  @override
  String get tripSchedules => 'ගමන් කාලසටහන්';

  @override
  String get tripTrips => 'ගමන්';

  @override
  String get tripReturnTrips => 'ආපසු ගමන්';

  @override
  String get tripNew => 'ආපසු ගමනක් සාදන්න';

  @override
  String get tripWhere => 'කොහේද, කවදාද';

  @override
  String get tripFrom => 'සිට';

  @override
  String get tripTo => 'දක්වා';

  @override
  String get tripDate => 'දිනය';

  @override
  String get tripLeaves => 'පිටත් වන වේලාව';

  @override
  String get tripArrives => 'ළඟා වන වේලාව';

  @override
  String tripEstimate(String time, String distance) {
    return '$time පමණ ළඟා වේ. මාර්ගයෙන් කි.මී. $distance. නිවැරදි වේලාව දන්නේ නම් ලියන්න.';
  }

  @override
  String get tripEditStops => 'නැවතුම් වෙනස් කරන්න';

  @override
  String get tripPickup => 'නැගෙන ස්ථානය';

  @override
  String get tripDropoff => 'බසින ස්ථානය';

  @override
  String tripPickupAt(String place, String time) {
    return 'නැගෙන ස්ථානය: $place, $time';
  }

  @override
  String tripDropoffAt(String place, String time) {
    return 'බසින ස්ථානය: $place, $time';
  }

  @override
  String get tripStopKind => 'මගීන්';

  @override
  String get tripPlace => 'ස්ථානය';

  @override
  String get tripTime => 'වේලාව';

  @override
  String get tripAddPickup => 'නැගෙන ස්ථානයක් එක් කරන්න';

  @override
  String get tripAddDropoff => 'බසින ස්ථානයක් එක් කරන්න';

  @override
  String get tripPlainStops => 'ආරම්භය සහ අවසානය පමණි';

  @override
  String get tripOwnStop => 'ඔබේ කාර්යාලය වැනි ඔබේම නැවතුමක් එක් කරන්න';

  @override
  String get tripOwnStopName => 'නැවතුමේ නම';

  @override
  String get tripOwnStopSave => 'නැවතුම සුරකින්න';

  @override
  String get tripOwnStopSaved => 'සුරකින ලදී. දැන් එය ස්ථානයක් ලෙස තෝරාගත හැක.';

  @override
  String get tripSell => 'ඔබට එය විකුණන්න අවශ්‍ය කොහේද?';

  @override
  String get tripBoth => 'කොටස් දෙකේම';

  @override
  String get tripBothHelp =>
      'මුලින්ම තහවුරු වන වෙන්කිරීම තීරණය කරයි: ආසනද, සම්පූර්ණ වෑනයද';

  @override
  String get tripSeatsOnly => 'ආසන වෙන්කිරීම පමණි';

  @override
  String get tripSeatsOnlyHelp => 'මගීන් වෑනය බෙදා ගනී';

  @override
  String get tripFullVan => 'සම්පූර්ණ වෑනය';

  @override
  String get tripFullVanOnly => 'සම්පූර්ණ වෑන් කුලියට පමණි';

  @override
  String get tripFullVanHelp => 'එක් කණ්ඩායමක් වෑනය ගනී';

  @override
  String get tripSeatPrice => 'ආසනයක මිල, LKR';

  @override
  String get tripVanPrice => 'සම්පූර්ණ වෑනයේ මිල, LKR';

  @override
  String get tripTransfers => 'වෙනත් සමාගම්වල මගීන් මෙම ගමනට මාරු කළ හැක';

  @override
  String get tripNote => 'මගීන් සඳහා සටහන';

  @override
  String get tripWhichVan => 'කුමන වෑනයද?';

  @override
  String get tripTimesFirst => 'පළමුව ස්ථාන, දිනය සහ වේලාව තෝරන්න.';

  @override
  String tripVanSeats(String vehicle, String count) {
    return '$vehicle, ආසන $count';
  }

  @override
  String tripDriverFree(String name) {
    return 'රියදුරු: $name, එම වේලාවේ නිදහස්';
  }

  @override
  String get tripVanNotApproved => 'තවම අනුමත කර නැත, හෝ භාවිතයේ නැත';

  @override
  String get tripVanPapers => 'ගමන අවසන් වීමට පෙර ලේඛනයක් කල් ඉකුත් වේ';

  @override
  String get tripDriverNotApproved => 'තවම අනුමත කර නැත';

  @override
  String get tripDriverLicence => 'ගමන අවසන් වීමට පෙර බලපත්‍රය කල් ඉකුත් වේ';

  @override
  String get tripBusy => 'එම වේලාවේ වෙනත් ගමනක් ඇත';

  @override
  String get tripPreview => 'මගීන් දකින දේ';

  @override
  String get tripSeats => 'ආසන';

  @override
  String get tripSeat => 'ආසනය';

  @override
  String get tripIfAll => 'සියලු ආසන විකිණුණහොත්';

  @override
  String get tripIfVan => 'වෑනය කුලියට ගතහොත්';

  @override
  String tripCommission(String percent) {
    return 'අපගේ කොමිස් මුදල, $percent%';
  }

  @override
  String get tripYouGet => 'ඔබට ලැබෙන්නේ';

  @override
  String get tripPublish => 'ගමන පළ කරන්න';

  @override
  String get tripSave => 'පසුවට සුරකින්න';

  @override
  String get tripSavedOnly => 'ගමන කෙටුම්පතක් ලෙස සුරැකි නමුත් විකිණීමට නැත.';

  @override
  String get tripComing => 'ඉදිරියට';

  @override
  String get tripOnRoad => 'ගමනේ';

  @override
  String get tripFinished => 'අවසන්';

  @override
  String get tripCancelled => 'අවලංගුයි';

  @override
  String get tripPaused => 'නවතා ඇත';

  @override
  String get tripDraft => 'කෙටුම්පත';

  @override
  String get tripSoldOut => 'විකිණී අවසන්';

  @override
  String get tripNone => 'මෙහි ගමන් නැත.';

  @override
  String get tripLeavesColumn => 'පිටත් වීම';

  @override
  String get tripRoute => 'මාර්ගය';

  @override
  String get tripSeatsSold => 'විකුණූ ආසන';

  @override
  String tripSold(String sold, String count) {
    return '$count න් $sold';
  }

  @override
  String get tripType => 'වර්ගය';

  @override
  String get tripNext => 'ඊළඟ ගමන්';

  @override
  String get tripAll => 'සියලු ගමන්';

  @override
  String get tripEmpty => 'හිස්ව ආපසු එනවාද?';

  @override
  String get tripEmptyHelp => 'ආපසු ගමන පළ කර ආසන විකුණන්න.';

  @override
  String get tripDetails => 'ගමන';

  @override
  String get tripReference => 'යොමු අංකය';

  @override
  String get tripStops => 'නැවතුම්';

  @override
  String get tripDraftHelp => 'මෙම ගමන තවම කිසිවෙකුට නොපෙනේ, වෑනය වෙන් කර නැත.';

  @override
  String get tripContinue => 'දිගටම කර පළ කරන්න';

  @override
  String get tripChange => 'මෙම ගමන වෙනස් කරන්න';

  @override
  String get tripUnpublish => 'විකිණීමෙන් ඉවත් කර වෙනස් කරන්න';

  @override
  String get tripCancel => 'ගමන අවලංගු කරන්න';

  @override
  String get tripCancelSure => 'මෙම ගමන සදහටම අවලංගු කරන්නද?';

  @override
  String get tripReason => 'හේතුව';

  @override
  String get tripOtherDriver => 'වෙනත් රියදුරෙක්';

  @override
  String get tripReplace => 'රියදුරු මාරු කරන්න';

  @override
  String get tripReplaceHelp => 'රියදුරන් දෙදෙනාටම පණිවිඩයක් ලැබේ.';

  @override
  String tripSchedulesFrom(String from, String until) {
    return 'ගමන් කාලසටහන්, $from සිට $until දක්වා';
  }

  @override
  String get tripScheduleTitle => 'සෑම වෑනයකටම වෙනම කාලසටහනක්';

  @override
  String get tripScheduleRules => 'කාලසටහන පරීක්ෂා කරන දේ';

  @override
  String get tripScheduleRulesHelp =>
      'වෑන් දෙකක් එකවර ගමනේ යෙදිය හැක. එක් වෑනයකට හෝ එක් රියදුරෙකුට එකවර ගමන් දෙකක් තිබිය නොහැක.';

  @override
  String get tripVanAndDriver => 'වෑනය සහ රියදුරු';

  @override
  String get tripNotOnSale => 'විකිණීමට නැත';

  @override
  String get tripDayOff => 'නිවාඩු';

  @override
  String get tripFree => 'නිදහස්';

  @override
  String get ownBack => 'ආපසු';

  @override
  String get errorLeaveTrip =>
      'මෙම දිනවල රියදුරුට ගමනක් ඇත. පළමුව එය වෙනත් රියදුරෙකුට දෙන්න.';

  @override
  String get errorAmount => 'මුදලක් ලියන්න, උදා. 4500.';

  @override
  String get errorTripVanBusy => 'එම වේලාවේ මෙම වෑනයට වෙනත් ගමනක් ඇත.';

  @override
  String get errorTripDriverBusy => 'එම වේලාවේ මෙම රියදුරුට වෙනත් ගමනක් ඇත.';

  @override
  String get errorTripDriver => 'එම වේලාවේ නිදහස්, අනුමත රියදුරෙකු තෝරන්න.';

  @override
  String get errorTripVan =>
      'මෙම වෑනය අනුමත නැත, හෝ ගමන අවසන් වීමට පෙර ලේඛනයක් කල් ඉකුත් වේ.';

  @override
  String get errorTripCompany => 'ගමන් විකිණීමට පෙර ඔබේ සමාගම අනුමත විය යුතුය.';

  @override
  String get errorTripTimes =>
      'ගමනක් අනාගතයේ, දින 180ක් ඇතුළත ආරම්භ විය යුතු අතර පැය 36 නොඉක්මවිය යුතුය.';

  @override
  String get errorTripStops =>
      'නැවතුම් පරීක්ෂා කරන්න. පළමුවැන්න නැගෙන ස්ථානයක්, අවසාන එක බසින ස්ථානයක්, සියලු වේලාවන් ගමන තුළ, එක් ස්ථානයක් එක් වරක් පමණි.';

  @override
  String get errorTripChanged => 'මෙම ගමන වෙනස් වී ඇත. පිටුව නැවත පූරණය කරන්න.';

  @override
  String get errorTripPassengers =>
      'මගීන් මෙම ගමන වෙන්කර ඇති නිසා එය වෙනස් කළ නොහැක. ඔබට එය අවලංගු කළ හැකි අතර ඔවුන්ට සම්පූර්ණ මුදල ආපසු ලැබේ.';

  @override
  String get errorTripSamePlace => 'වෙනස් ස්ථාන දෙකක් තෝරන්න.';

  @override
  String get errorTripPlace => 'ස්ථානවලින් එකක් තවදුරටත් භාවිත කළ නොහැක.';

  @override
  String get errorTripStopExists => 'මෙම නගරයේ මෙම නමින් නැවතුමක් දැනටමත් ඇත.';

  @override
  String get errorTripStopTown => 'නැවතුම සඳහා නගරයක් තෝරන්න.';

  @override
  String get errorTripChooseVan => 'වෑනයක් තෝරන්න.';

  @override
  String get errorTripIncomplete => 'තව යමක් අඩුයි. සලකුණු කළ තැන් බලන්න.';

  @override
  String get serviceTitle => 'දෛනික සේවා';

  @override
  String get serviceAdd => 'දෛනික සේවාවක් එක් කරන්න';

  @override
  String get serviceNew => 'නව දෛනික සේවාවක්';

  @override
  String get serviceNone =>
      'ඔබට තවම දෛනික සේවාවක් නැත. වෑනයක් එකම මාර්ගයේ නිතර ගමන් කරයි නම් එකක් එක් කරන්න.';

  @override
  String serviceName(String from, String to, String time) {
    return '$from සිට $to දක්වා, $time';
  }

  @override
  String get serviceRunning => 'ක්‍රියාත්මකයි';

  @override
  String serviceRunsOn(String days) {
    return 'ධාවනය වන දින: $days';
  }

  @override
  String get serviceEveryDay => 'සෑම දිනම';

  @override
  String serviceDaysAWeek(String count) {
    return 'සතියට දින $count';
  }

  @override
  String get serviceFirstDay => 'පළමු දිනය';

  @override
  String get serviceLastDay => 'අවසන් දිනය (ඇත්නම්)';

  @override
  String get serviceUsualVan => 'සුපුරුදු වාහනය';

  @override
  String get serviceTransfers => 'වෙනත් සමාගම්වල මගීන් මෙම ගමන්වලට මාරු කළ හැක';

  @override
  String get serviceDriverNote =>
      'වෑනයේ ප්‍රධාන රියදුරු ධාවනය කරයි. ඔහු හෝ ඇය නිදහස් නැති විට අමතර රියදුරෙක් එම දිනය භාර ගනී.';

  @override
  String get serviceChangeNote =>
      'වෙනස්කම් වෙන්කිරීම් නැති දිනවලට පමණක් අදාළයි. වෙන් කළ දින එලෙසම පවතී.';

  @override
  String get serviceStart => 'සේවාව ආරම්භ කරන්න';

  @override
  String get serviceSave => 'වෙනස්කම් සුරකින්න';

  @override
  String get serviceSaved => 'සුරැකුණා. ඉදිරි දින නව සැලැස්ම අනුගමනය කරයි.';

  @override
  String get servicePause => 'සේවාව තාවකාලිකව නවත්වන්න';

  @override
  String get serviceResume => 'නැවත ආරම්භ කරන්න';

  @override
  String get serviceNextDays => 'ඉදිරි දින';

  @override
  String get serviceNoDays => 'විකිණීමට දින නැත.';

  @override
  String get serviceDay => 'දිනය';

  @override
  String get serviceState => 'තත්ත්වය';

  @override
  String get serviceOpen => 'විවෘතයි';

  @override
  String get serviceAsBefore => 'වෙනසට පෙර පරිදි';

  @override
  String get serviceVanBusy => 'වෑනයට වෙනත් ගමනක් ඇත';

  @override
  String get serviceNoDriver => 'මෙම වෑනයේ රියදුරෙක් නිදහස් නැත';

  @override
  String serviceAllDays(String count) {
    return 'දින $countම';
  }

  @override
  String get serviceFewerDays => 'අඩු දින';

  @override
  String get serviceTryAgain => 'අඩු දින නැවත උත්සාහ කරන්න';

  @override
  String get errorServiceDays => 'සතියේ අවම වශයෙන් එක් දිනයක් තෝරන්න.';

  @override
  String get errorServiceDates =>
      'අවසන් දිනය අතීතයේ හෝ පළමු දිනයට පෙර විය නොහැක.';

  @override
  String get errorServiceDayFixed =>
      'දෛනික සේවාවක ගමනක් එම දිනයේම පවතී. එම දිනයේම වේලාවක් තෝරන්න.';

  @override
  String get leadTitle => 'සම්පූර්ණ වෑන් කුලිය';

  @override
  String get leadRequests => 'ඉල්ලීම්';

  @override
  String get leadNone =>
      'ඔබේ වෑන්වලට ගැළපෙන ඉල්ලීම් නැත. අලුත් ඒවා මෙහි පෙන්වයි.';

  @override
  String leadAnswerBy(String time) {
    return '$time ට පෙර පිළිතුරු දෙන්න';
  }

  @override
  String get leadWhen => 'කවදාද';

  @override
  String leadBags(String count) {
    return 'විශාල බෑග්: $count';
  }

  @override
  String get leadWants => 'අවශ්‍ය දේ';

  @override
  String get leadDistance => 'දුර';

  @override
  String leadKm(String count) {
    return 'කි.මී. $count පමණ';
  }

  @override
  String get leadYourPrice => 'ඔබේ මිල';

  @override
  String get leadPrice => 'ගමන සඳහා මිල, LKR';

  @override
  String get leadWaiting => 'ඇතුළත් රැඳී සිටීම, පැය';

  @override
  String get leadExtraHour => 'අමතර පැයකට, LKR';

  @override
  String leadGivesWay(String trip, String time) {
    return 'මෙම වෑන් එක ආසන ද විකුණයි: $trip, $time.';
  }

  @override
  String get leadGivesWayHelp =>
      'තවම කිසිවෙකු වෙන් කර නැත. මෙම පාරිභෝගිකයා ගෙවන අතරතුර එම ගමන නවතී. කුලිය තහවුරු වූ විට එය ඉවත් වේ.';

  @override
  String get leadFuel => 'ඉන්ධන ඇතුළත්';

  @override
  String get leadTolls => 'මාර්ග ගාස්තු ඇතුළත්';

  @override
  String get leadParking => 'රථගාල් ගාස්තු ඇතුළත්';

  @override
  String get leadSend => 'මිල යවන්න';

  @override
  String get leadDismiss => 'උනන්දුවක් නැත';

  @override
  String get leadNoVan => 'මෙම ගමනට ඔබේ වෑන් හෝ රියදුරන් කිසිවෙකු නිදහස් නැත.';

  @override
  String leadSent(String time) {
    return 'මිල යවන ලදී. පාරිභෝගිකයාට $time දක්වා පිළිගත හැක.';
  }

  @override
  String get leadPaying => 'පාරිභෝගිකයා ඔබේ මිල පිළිගෙන ගෙවමින් සිටී.';

  @override
  String get leadWon =>
      'පාරිභෝගිකයා ඔබේ වෑන් එක කුලියට ගත්තා. ගමන ඔබේ ලැයිස්තුවේ ඇත.';

  @override
  String get leadLost => 'පාරිභෝගිකයා මෙම මිල ගත්තේ නැත.';

  @override
  String get leadWithdraw => 'මිල ආපසු ගන්න';

  @override
  String get leadPillSent => 'මිල යැව්වා';

  @override
  String get leadPillPaying => 'ගෙවමින්';

  @override
  String get leadPillWon => 'කුලියට ගත්තා';

  @override
  String get leadPillLost => 'ගත්තේ නැත';

  @override
  String get errorLeadAnswered => 'මෙම ගමනට ඔබ දැනටමත් මිලක් යවා ඇත.';

  @override
  String get errorLeadTaken =>
      'පාරිභෝගිකයා මෙම මිල ගෙවමින් සිටී. ආපසු ගත නොහැක.';

  @override
  String get errorLeadWaiting => '0 සිට 12 දක්වා අංකයක් ඇතුළත් කරන්න.';

  @override
  String get extraWhat => 'මෙය කුමක් සඳහාද?';

  @override
  String get extraAmount => 'මුදල, LKR';

  @override
  String get extraNote => 'මගියාට කෙටි සටහනක්';

  @override
  String get extraMust => 'මගියා මෙය අනුමත කළ යුතුය. ඔවුන් යෙදුමෙන් ගෙවයි.';

  @override
  String get extraSend => 'මගියාට යවන්න';

  @override
  String get extraBack => 'ආපසු ගන්න';

  @override
  String get extraAsked => 'මගියා එනතෙක් බලා සිටී';

  @override
  String get errorExtraInput =>
      'කුමක් සඳහාදැයි තෝරා, මුදල සහ කෙටි සටහනක් ඇතුළත් කරන්න.';

  @override
  String get errorExtraLate =>
      'අමතර ගාස්තු යැවිය හැක්කේ පැමිණීමෙන් දිනක් යනතුරු පමණි.';

  @override
  String get errorExtraMany =>
      'අනෙක් ගාස්තුවලට මගියා පිළිතුරු දෙන තෙක් රැඳී සිටින්න.';

  @override
  String extraMost(String kind, String amount) {
    return '$kind, උපරිමය $amount';
  }

  @override
  String get errorExtraOff => 'අමතර ගාස්තු දැනට අක්‍රීයයි.';

  @override
  String get errorExtraKind => 'මෙම වර්ගයේ අමතර ගාස්තුවකට අවසර නැත.';

  @override
  String get errorExtraHigh =>
      'මෙම වර්ගයට අවසර දී ඇති ප්‍රමාණයට වඩා මුදල වැඩිය.';

  @override
  String get moveTitle => 'මගීන් වෙනත් වෑන් රථයකට මාරු කරන්න';

  @override
  String moveFrom(String company) {
    return '$company මගීන් මාරු කරන්න';
  }

  @override
  String get moveWhich => 'ඔවුන් මාරු වන්නේ කුමන වෑන් රථයටද?';

  @override
  String moveTarget(String time, String sold, String seats, String free) {
    return 'පිටත් වන්නේ $time. විකුණා ඇත: $seats න් $sold. හිස්: $free.';
  }

  @override
  String moveNotPossible(String company, String free, String count) {
    return '$company තෝරාගත නොහැක. එහි හිස් ආසන ($free) ඔබේ මගීන්ට ($count) නොගැළපේ.';
  }

  @override
  String get moveWho => 'මාරු වන මගීන්';

  @override
  String get moveBooking => 'වෙන් කිරීම';

  @override
  String get moveSeatNow => 'දැන් ආසනය';

  @override
  String get moveSeatNew => 'නව ආසනය';

  @override
  String get moveFew => 'ආසන ස්වල්පයක් විකුණා ඇත';

  @override
  String get moveMinimum => 'ධාවනයට අවම ගණන';

  @override
  String get moveUntil => 'මාරු කළ හැකි අවසන් වේලාව';

  @override
  String moveUntilHelp(String hours) {
    return 'එය මෙම ගමන පිටත් වීමට පැය $hours කට පෙරය.';
  }

  @override
  String get moveHappens => 'සිදුවන දේ';

  @override
  String get moveWith => 'ඔවුන් ගමන් කරන්නේ';

  @override
  String get moveExtra => 'පාරිභෝගිකයින් අමතරව ගෙවන මුදල';

  @override
  String get moveGetMoved => 'මාරු කළහොත් ඔබට ලැබෙන මුදල';

  @override
  String get moveGetRuns => 'ගමන ධාවනය වුවහොත් ඔබට ලැබෙන මුදල';

  @override
  String get moveTell =>
      'ඔවුන්ට වහාම නව ආසන, පණිවිඩයක් සහ නව ටිකට්පතක් ලැබේ. ඔවුන් තව කිසිවක් ගෙවන්නේ නැත.';

  @override
  String moveTellBoth(String time) {
    return '$time දක්වා සෑම මගියෙකුටම වෙනත් ගමනක් තෝරාගැනීමට, හෝ ප්‍රතික්ෂේප කර මුදල් ආපසු ගැනීමට හැකිය.';
  }

  @override
  String moveTellRefuse(String time) {
    return '$time දක්වා සෑම මගියෙකුටම ප්‍රතික්ෂේප කර මුදල් ආපසු ගත හැකිය.';
  }

  @override
  String moveTellOther(String time) {
    return '$time දක්වා සෑම මගියෙකුටම වෙනත් ගමනක් තෝරාගත හැකිය.';
  }

  @override
  String get moveSilentTravel => 'පිළිතුරක් නැත්නම් ඔවුන් ගමන් කරයි.';

  @override
  String get moveSilentRefund => 'පිළිතුරක් නැත්නම් ඔවුන්ට මුදල් ආපසු ලැබේ.';

  @override
  String moveButton(String count) {
    return 'මගීන් මාරු කරන්න: $count';
  }

  @override
  String get moveRun => 'සැලසුම් කළ පරිදි ගමන ධාවනය කරන්න';

  @override
  String get moveLeave => 'ගමන එලෙසම තබන්න';

  @override
  String get moveDone => 'මගීන්ට අනෙක් වෑන් රථයේ ආසන සහ නව ටිකට්පත් ඇත.';

  @override
  String moveOpen(String count) {
    return 'තවම පිළිතුරු නොදුන්: $count';
  }

  @override
  String get moveAnswers => 'පිළිතුරු';

  @override
  String get moveBefore => 'පෙර';

  @override
  String get moveNow => 'දැන්';

  @override
  String get moveAnswer => 'පිළිතුර';

  @override
  String moveCompanySeat(String company, String seat) {
    return '$company, ආසනය $seat';
  }

  @override
  String get moveAccepted => 'පිළිගත්තා';

  @override
  String moveCanRefuse(String time) {
    return '$time දක්වා පිළිතුරු දිය හැකිය';
  }

  @override
  String get moveChoseOther => 'වෙනත් ගමනක් තෝරාගත්තා';

  @override
  String get moveRefused => 'ප්‍රතික්ෂේප කළා, මුදල් ආපසු ලැබේ';

  @override
  String get moveNoAnswer => 'පිළිතුරක් නැත';

  @override
  String get moveRules => 'එක් එක් පිළිතුරෙන් සිදුවන දේ';

  @override
  String get moveYes => 'ඔව්';

  @override
  String get moveTravels => 'නව වෑන් රථයේ ගමන් කරයි';

  @override
  String get moveOther => 'වෙනත් ගමනක්';

  @override
  String get moveOtherMeans => 'එම මාර්ගය සහ දිනය, අමතර වියදමක් නැත';

  @override
  String get moveRefund => 'මුදල් ආපසු';

  @override
  String moveRefundMeans(String percent) {
    return '$percent% ආපසු';
  }

  @override
  String get moveClosed =>
      'මෙම ගමන වසා ඇත. එහි වෑන් රථය සහ රියදුරු නැවත නිදහස්.';

  @override
  String get moveOff => 'මගීන් මාරු කිරීම තවම සක්‍රිය කර නැත.';

  @override
  String get moveNotOnSale =>
      'මෙම ගමන විකිණීමට නැත, එබැවින් කිසිවෙකු මාරු කළ නොහැක.';

  @override
  String get moveNobody => 'මෙම ගමනේ කිසිවෙකු ආසනයක් වෙන් කර නැත.';

  @override
  String get moveTooLate => 'මෙම ගමනේ මගීන් මාරු කිරීමට ප්‍රමාද වැඩියි.';

  @override
  String get moveNoTrip =>
      'මෙම මාර්ගයේ, මෙම දිනයේ වෙනත් කිසිදු වෑන් රථයක ප්‍රමාණවත් හිස් ආසන නැත.';

  @override
  String get moveGetsOn => 'නගින ස්ථානය';

  @override
  String get moveYouReceive => 'ඔබට ලැබෙන මුදල';

  @override
  String get moveMovedHere => 'මෙහි මාරු කළ';

  @override
  String get moveReceiveHelp =>
      'මාරු කළ මගියෙකු සඳහා ඔබේම ආසන මිල, හෝ පළමු කොමිස් මුදලින් පසු ඉතිරිය අඩු නම් එය ඔබට ලැබේ. අපි කිසි විටෙකත් දෙවරක් කොමිස් නොගනිමු.';

  @override
  String tripCancelRefund(String count) {
    return 'මෙම ගමන සදහටම අවලංගු කරන්නද? මගීන්: $count. සියලු දෙනාට සම්පූර්ණ මුදල ආපසු ලැබෙන අතර මෙම ගමනෙන් ඔබට ආදායමක් නැත.';
  }

  @override
  String get tripRun => 'ආරම්භය සහ අවසානය';

  @override
  String get tripRunHelp =>
      'රියදුරු මෙය රියදුරු යෙදුමෙන් කරයි. රියදුරුට නොහැකි නම් ඔබට මෙහි කළ හැක. ඔබට මුදල් ලැබෙන්නේ අවසන් කළ ගමන් සඳහා පමණි.';

  @override
  String get tripStarted => 'ආරම්භ කළේ';

  @override
  String get tripEnded => 'අවසන් කළේ';

  @override
  String get tripNotFinished => 'තවම අවසන් කර නැත';

  @override
  String get earnDownload => 'වාර්තාව බාගන්න';

  @override
  String get earnBankLink => 'මගේ බැංකු ගිණුමට යන්න';

  @override
  String get earnBankChange => 'ගිණුම වෙනස් කරන්න';

  @override
  String get earnReturnedHelp =>
      'බැංකුව මෙම මුදල ආපසු එවා ඇත. ඔබේ බැංකු ගිණුම පරීක්ෂා කරන්න. ඉන්පසු අපි නැවත යවමු.';

  @override
  String get cashPill => 'මුදලින් ගෙවයි';

  @override
  String get cashTaken => 'ලබාගත් අය';

  @override
  String get cashRecord => 'මුදල් සටහන් කරන්න';

  @override
  String get cashRecordHelp =>
      'ඔබේ රියදුරු රියදුරු යෙදුමේ මුදල් සටහන් කරයි. එය කළ නොහැකි වූ විට පමණක් මෙහි සටහන් කරන්න.';

  @override
  String get cashCorrect => 'නිවැරදි කරන්න';

  @override
  String get cashCorrectHelp =>
      'ඉන් පසු මෙම සටහන ගණන් ගන්නේ නැත. මගියාට පණිවිඩයක් ලැබේ. ඉන්පසු නිවැරදි මුදල සටහන් කරන්න.';

  @override
  String cashCorrectWhy(String receipt) {
    return '$receipt වැරදි ඇයි?';
  }

  @override
  String get cashCorrectYes => 'මෙම සටහන ආපසු ගන්න';

  @override
  String cashCorrected(String reason) {
    return 'නිවැරදි කළා: $reason';
  }

  @override
  String get errorCashReason => 'සටහන වැරදි ඇයි කියා ලියන්න.';

  @override
  String get errorCashSettled =>
      'මෙම මුදල දැනටමත් ගෙවීමක ඇත. උදව් කණ්ඩායමෙන් අසන්න.';

  @override
  String get cashShort =>
      'කොමිස් මුදල කාඩ් මුදලට වඩා වැඩි නම්, ඉතිරිය ඔබේ ඊළඟ ගෙවීමෙන් අඩු කෙරේ.';

  @override
  String get boardMissedYes => 'ඔව්, මෙම මගියා පැමිණියේ නැත';

  @override
  String get askedTitle => 'පැමිණිල්ලක් ගැන ප්‍රශ්නයක්';

  @override
  String get askedTeam => 'අපේ කණ්ඩායම';

  @override
  String get askedYou => 'ඔබ';

  @override
  String get askedReply => 'ඔබේ පැත්තෙන් සිදු වුණේ කුමක්ද?';

  @override
  String get askedHelp => 'මෙය කියවන්නේ අපේ කණ්ඩායම පමණයි, මගියා නොවේ.';

  @override
  String get askedClosed =>
      'මෙය තීරණය කර ඇත. මුදල් ආපසු යනවා නම් ඔබට දැනුම්දීමක් ලැබේ.';

  @override
  String get askedBooking => 'වෙන් කිරීම';

  @override
  String get bookingsTitle => 'වෙන්කිරීම්';

  @override
  String get bookingsEvery => 'සෑම වෙන්කිරීමක්ම සහ එහි මුදල';

  @override
  String get bookingsNone => 'ඔබට තවම වෙන්කිරීම් නැත.';

  @override
  String get bookingsHelp =>
      'මගියා අපට ගෙවයි. අපි කොමිස් මුදල තබාගෙන ගමනෙන් පසු ඉතිරිය ඔබේ බැංකුවට යවමු. මුදලින් ගෙවූ විට ගාස්තුව ඔබේ රියදුරු ළඟ ඇති අතර කොමිස් මුදල ඊළඟ ගෙවීමෙන් අඩු කරමු.';

  @override
  String get bookingsWho => 'මගියා';

  @override
  String bookingsSeats(String name, String count) {
    return '$name, ආසන: $count';
  }

  @override
  String bookingsVan(String name) {
    return '$name, සම්පූර්ණ වෑන්';
  }

  @override
  String get bookingsAway => 'වෙනත් සමාගමකට මාරු කළා';

  @override
  String get bookingsCash => 'මුදල්';

  @override
  String get bookingsMore => 'පැරණි වෙන්කිරීම් පෙන්වන්න';

  @override
  String get layoutChoose => 'ආසන සැලැස්ම තෝරන්න';

  @override
  String get layoutStandard => 'සාමාන්‍ය වෑන් රථය';

  @override
  String get layoutStandardHelp => 'සියලු මගී ආසන වෙන් කළ හැක';

  @override
  String get layoutBus => 'බස් ආකාරයේ වෑන් රථය';

  @override
  String get layoutBusHelp => 'අවසාන පේළිය ලබා ගත නොහැක';

  @override
  String get layoutNone => 'ආසන නැත, සම්පූර්ණ වෑන් රථය පමණි';

  @override
  String get layoutNoneHelp =>
      'ඉදිරි ආසනය පමණි. මගීන් සම්පූර්ණ වෑන් රථය කුලියට ගනී';

  @override
  String get layoutCustom => 'තමන්ගේ සැලැස්ම';

  @override
  String get layoutCustomHelp =>
      'මුලින් සුරකින්න, පසුව ආසන තබා ලබා ගත හැකි ඒවා තෝරන්න';

  @override
  String layoutCounts(String open, String closed) {
    return 'ලබා ගත හැකි $open, ලබා ගත නොහැකි $closed';
  }

  @override
  String get layoutStartFrom => 'මෙයින් අරඹන්න';

  @override
  String get openSeatsTitle => 'මෙම ගමනේ ලබා ගත හැකි ආසන';

  @override
  String get openSeatsHelp =>
      'මෙම ගමනේ ආසනයක් ලබා ගත නොහැකි කිරීමට හෝ නැවත ලබා දීමට එය තට්ටු කරන්න. වෑන් රථයේ සැලැස්ම වෙනස් නොවේ.';

  @override
  String get openSeatsBookedStay => 'වෙන් කළ ආසන වෙනස් නොවේ.';

  @override
  String get openSeatsAsVan => 'වෑන් රථයේ ඇති පරිදි';

  @override
  String get openSeatsOwn => 'මෙම ගමනට තෝරා ඇත';

  @override
  String get openSeatsSave => 'ආසන සුරකින්න';

  @override
  String get openSeatsChoice => 'ආසන තේරීම';

  @override
  String get openSeatsPlan => 'ආසන සැලසුම';

  @override
  String get seatsAvailable => 'ලබා ගත හැකි ආසන';

  @override
  String get seatsUnavailable => 'ලබා ගත නොහැකි ආසන';

  @override
  String get seatsBooked => 'වෙන් කළ ආසන';

  @override
  String get seatsHeld => 'දැන් ගෙවමින් පවතී';

  @override
  String get seatsLeft => 'ඉතිරි ආසන';

  @override
  String get seatsNobody => 'කිසිවක් නැත';

  @override
  String get errorSeatInUse =>
      'මෙම ආසනවලින් එකක් යමෙකු වෙන් කර ඇත, නැතහොත් වෙන් කරමින් සිටී. එය වෙනස් නොවේ.';

  @override
  String get errorSeatsChanged =>
      'වෑන් රථයේ ආසන වෙනස් වී ඇත. මෙම ගමනේ ආසන නැවත තෝරන්න.';

  @override
  String get errorSeatsFixed => 'මෙම ගමනේ ආසන තවදුරටත් වෙනස් කළ නොහැක.';

  @override
  String get errorNoSeatsOpen =>
      'අවම වශයෙන් එක් ආසනයක්වත් ලබා ගත හැකි විය යුතුය.';

  @override
  String get errorNoSeats =>
      'මෙම වෑන් රථයේ වෙන වෙනම විකිණීමට ආසන නැත. සම්පූර්ණ වෑන් කුලියට පමණි යන්න තෝරන්න.';

  @override
  String get layoutCustomApp =>
      'මෙය තෝරා සුරකින්න. පසුව සමාගම් වෙබ් අඩවියේ ආසන තබන්න';

  @override
  String get ownReviews => 'සමාලෝචන';

  @override
  String get ownReviewsAll => 'සියලු සමාලෝචන';

  @override
  String ownReviewsStars(String stars) {
    return 'තරු $stars';
  }

  @override
  String get ownReviewsLow => 'තරු 3 ක් හෝ අඩු';

  @override
  String get ownReviewsNewest => 'අලුත්ම ඒවා මුලින්';

  @override
  String get ownReviewsNone => 'මෙහි තවම සමාලෝචන නැත.';

  @override
  String get ownReviewsNoComment => 'අදහසක් නැත';

  @override
  String get ownReviewsRating => 'ඔබේ ශ්‍රේණිගත කිරීම';

  @override
  String get ownReviewsVans => 'එක් එක් වෑන් රථයට';

  @override
  String get ownReviewsHow => 'සමාලෝචන ක්‍රියා කරන ආකාරය';

  @override
  String get ownReviewsHowText =>
      'මගියෙකුට එක් එක් වෙන්කිරීම සඳහා ගමනෙන් පසු එක් සමාලෝචනයක් ලිවිය හැකිය. වෑන් රථයක් තෝරන විට පාරිභෝගිකයන් ඔබේ ශ්‍රේණිගත කිරීම දකී. ඔබට සමාලෝචනයක් වෙනස් කිරීමට හෝ මැකීමට නොහැකිය.';

  @override
  String get ownSettings => 'සැකසීම්';

  @override
  String get ownSettingsProfile => 'සමාගම් පැතිකඩ';

  @override
  String get ownSettingsName => 'පාරිභෝගිකයන් දකින නම';

  @override
  String get ownSettingsNameHelp =>
      'සෑම ගමනකම සහ ටිකට් පතකම පාරිභෝගිකයන් මෙම නම දකී. අපි එය ඔබේ ලේඛන සමඟ පරීක්ෂා කළ නිසා, එය වෙනස් කළ හැක්කේ අපගේ කණ්ඩායමට පමණි.';

  @override
  String get ownSettingsPhone => 'සම්බන්ධතා අංකය';

  @override
  String get ownSettingsPhoneHelp =>
      'අපගේ කණ්ඩායම මෙම අංකයට අමතයි. පාරිභෝගිකයන්ට එය නොපෙනේ.';

  @override
  String get ownSettingsTell => 'මට දැනුම් දිය යුතු දේ';

  @override
  String get ownSettingsBookings => 'නව හෝ අවලංගු කළ වෙන්කිරීමක්';

  @override
  String get ownSettingsFew => 'වෙන්කිරීම් අඩු ගමනක්, පෙර දින';

  @override
  String get ownSettingsHire => 'නව සම්පූර්ණ වෑන් කුලී ඉල්ලීමක්';

  @override
  String get ownSettingsPapers => 'ලේඛනයක් හෝ බලපත්‍රයක් ළඟදීම අවසන් වේ';

  @override
  String get ownSettingsReviews => 'නව සමාලෝචනයක්';

  @override
  String get ownSettingsAlways =>
      'පිවිසුම් කේත සහ ගෙවීම්, හදිසි අවස්ථා, මාරු කළ මගීන් සහ ඔබේ බැංකු ගිණුම පිළිබඳ පණිවිඩ සැමවිටම ලැබේ.';

  @override
  String get ownSettingsPlatform => 'වේදිකාව නියම කළ දේ';

  @override
  String get ownSettingsCommission => 'කොමිස්';

  @override
  String get ownSettingsRefund => 'මගියෙකු අවලංගු කළ විට ආපසු ගෙවීම';

  @override
  String ownSettingsFrom(String hours, String percent) {
    return 'පිටත් වීමට පැය $hours ක් හෝ ඊට පෙර: $percent%';
  }

  @override
  String ownSettingsLater(String percent) {
    return 'ඊට පසු: $percent%';
  }

  @override
  String get ownSettingsRulesHelp =>
      'නව වෙන්කිරීම් සඳහා. දැනට ඇති වෙන්කිරීම් ඒවා සිදු කළ විට තිබූ නීති අනුව පවතී.';

  @override
  String get ownSettingsAccount => 'ඔබේ නම, භාෂාව සහ ඉවත් වීම';

  @override
  String ownTodoFew(String trip, String sold, String count) {
    return '$trip: ආසන $count න් විකිණී ඇත්තේ $sold ක් පමණි';
  }

  @override
  String ownTodoHire(String count) {
    return 'ඔබේ මිල එනතුරු බලා සිටින මගීන්: $count';
  }

  @override
  String get shareCar => 'ඔබේ කාරය බෙදාගන්න';

  @override
  String get shareTitle => 'කොහොමටත් ඒ පැත්තට යනවාද? ඔබේ කාරය බෙදාගන්න.';

  @override
  String get shareNeeds => 'ඔබට අවශ්‍ය දේ';

  @override
  String get shareYou => 'ඔබ';

  @override
  String get shareNeedsYou => 'හැඳුනුම්පත, රියදුරු බලපත්‍රය';

  @override
  String get shareYourCar => 'ඔබේ කාරය';

  @override
  String get shareNeedsCar => 'ලියාපදිංචි සහතිකය, වාහන රක්ෂණය, ආදායම් බලපත්‍රය';

  @override
  String get shareForPayouts => 'ගෙවීම් සඳහා';

  @override
  String get shareNeedsBank => 'ඔබේම බැංකු ගිණුමක්';

  @override
  String get shareWeCheck =>
      'අපි සෑම පුද්ගලයෙකු සහ කාරයක්ම පරීක්ෂා කරමු. දෙකම අනුමත කළ පසු ඔබට ගමන් පළ කළ හැකියි.';

  @override
  String get shareSameLogin =>
      'වෑන් වෙන්කිරීම් සඳහා භාවිත කරන පිවිසුමම භාවිත කරන්න.';

  @override
  String get shareRegister => 'කාර් හිමිකරුවෙකු ලෙස ලියාපදිංචි වන්න';

  @override
  String shareStep(String step) {
    return 'පියවර 4න් $step';
  }

  @override
  String get shareAbout => 'ඔබ ගැන';

  @override
  String get shareLicence => 'බලපත්‍රය සහ බැංකුව';

  @override
  String get shareFeatures => 'කාරයේ පහසුකම්';

  @override
  String get shareEmergency => 'හදිසි ඇමතුම් අංකය';

  @override
  String get shareEmergencyHint =>
      'හදිසි අවස්ථාවකදී පමණක් අපි මෙම අංකය අමතමු. මගීන්ට එය නොපෙනේ.';

  @override
  String get shareIdentity => 'හැඳුනුම්පත';

  @override
  String get shareNextLicence => 'ඊළඟ: බලපත්‍රය සහ බැංකුව';

  @override
  String get shareNextCar => 'ඊළඟ: ඔබේ කාරය';

  @override
  String get shareNextFeatures => 'ඊළඟ: පහසුකම්';

  @override
  String get shareDrivingLicence => 'රියදුරු බලපත්‍රය සහ ඡායාරූපය';

  @override
  String get sharePhotoHint => 'මගීන්ට ඔබේ ඡායාරූපය පෙනේ.';

  @override
  String get shareSeats => 'ආසන, රියදුරුත් සමඟ';

  @override
  String get shareSeatsHint => 'ලියාපදිංචි සහතිකයේ ඇති පරිදි.';

  @override
  String get shareMoreCars =>
      'ඔබට පසුව තවත් කාර් එක් කළ හැකියි. සෑම කාරයක්ම වෙන වෙනම පරීක්ෂා කෙරේ.';

  @override
  String get shareGears => 'ගියර්';

  @override
  String get shareAutomatic => 'ඔටෝමැටික්';

  @override
  String get shareManual => 'මැනුවල්';

  @override
  String get shareStatus => 'ඔබේ ලියාපදිංචිය';

  @override
  String get shareCarOwner => 'කාර් හිමිකරු';

  @override
  String get shareApproved => 'ඔබ කාර් හිමිකරුවෙකු ලෙස අනුමත කර ඇත.';

  @override
  String get shareChecking =>
      'අපි ඔබේ ලියාපදිංචිය පරීක්ෂා කරමින් සිටිමු. ප්‍රතිඵලය මෙහි පෙන්වන්නෙමු.';

  @override
  String shareStillNeeded(String parts) {
    return 'තවම අවශ්‍යයි: $parts';
  }

  @override
  String get shareMyCars => 'මගේ කාර්';

  @override
  String get shareAddCar => 'කාරයක් එක් කරන්න';

  @override
  String get shareCarPapers => 'කාරයේ ලේඛන සහ ඡායාරූප';

  @override
  String shareSeatsOffered(String count) {
    return 'ගමනකදී ආසන $countක් ලබා දිය හැකියි';
  }

  @override
  String get shareInsuranceEnds => 'රක්ෂණය අවසන් වන දිනය';

  @override
  String get shareRevenueEnds => 'ආදායම් බලපත්‍රය අවසන් වන දිනය';

  @override
  String get shareNoModel => 'මගේ මාදිලිය මෙහි නැත';

  @override
  String get shareModelName => 'වෙළඳ නාමය, මාදිලිය සහ වර්ෂය';

  @override
  String get shareModelAsk => 'එය එක් කරන ලෙස ඉල්ලන්න';

  @override
  String get shareModelOpen =>
      'අපි මෙය පරීක්ෂා කරමින් සිටිමු. පිළිතුර මෙහි දිස්වේ.';

  @override
  String get shareModelAdded =>
      'එක් කළා. දැන් ඔබට එය ලැයිස්තුවෙන් තෝරාගත හැකියි.';

  @override
  String get shareModelRefused => 'අපට මෙම මාදිලිය පිළිගත නොහැක.';

  @override
  String get rideMine => 'මගේ කාරයෙන් යන ගමන්';

  @override
  String get rideNew => 'ගමනක් සාදන්න';

  @override
  String get rideClosedOwner =>
      'කාර් බෙදාගැනීම තවම විවෘත නැත. දැන් ගමන් සූදානම් කර, විවෘත වූ විට පළ කරන්න.';

  @override
  String get rideNone => 'ඔබට තවම ගමන් නැත.';

  @override
  String get rideWeekly => 'සතිපතා ගමන්';

  @override
  String get rideWeeklyOne => 'සතිපතා ගමන';

  @override
  String get rideOften => 'කොපමණ වාරයක්ද?';

  @override
  String get rideOnce => 'එක් පැත්තකට';

  @override
  String get rideOnceHelp => 'මේ ගමන පමණි';

  @override
  String get rideReturn => 'ආපසු ගමනත් සමඟ';

  @override
  String get rideReturnHelp => 'ගමන් දෙකක්, වෙන වෙනම වෙන් කෙරේ';

  @override
  String get rideWeek => 'සෑම සතියකම';

  @override
  String get rideWeekHelp => 'සෑම සතියකම එකම දින සහ වේලාව';

  @override
  String get rideBackDay => 'ආපසු එන දිනය';

  @override
  String get rideBackLeaves => 'ආපසු පිටත් වන වේලාව';

  @override
  String get rideMonFri => 'සඳුදා සිට සිකුරාදා';

  @override
  String get rideSatSun => 'සෙනසුරාදා සහ ඉරිදා';

  @override
  String get rideStops => 'මඟ නැවතුම්';

  @override
  String rideStop(String number) {
    return 'නැවතුම $number';
  }

  @override
  String get rideStopAdd => 'නැවතුමක් එක් කරන්න';

  @override
  String get rideStopOn => 'මෙතැනින් නැගිය හැක';

  @override
  String get rideStopOff => 'මෙතැනින් බැසිය හැක';

  @override
  String get rideCar => 'කාරය';

  @override
  String get rideSeats => 'ඔබ ලබා දෙන ආසන';

  @override
  String rideUpTo(String count) {
    return 'උපරිම $count';
  }

  @override
  String get rideDetour => 'උපරිම වටරවුම, කි.මී.';

  @override
  String get rideBags => 'එක් අයෙකුට බෑග්';

  @override
  String get rideBagKg => 'බෑගයක බර, කි.ග්‍රෑ.';

  @override
  String get rideWishes => 'ඔබේ කැමැත්ත';

  @override
  String get rideOwnerWishes => 'හිමිකරුගේ කැමැත්ත';

  @override
  String get rideNoSmoking => 'දුම්පානය නැත';

  @override
  String get ridePets => 'සුරතල් සතුන් රැගෙන ආ හැක';

  @override
  String get rideQuiet => 'නිහඬ ගමනක්';

  @override
  String get rideWomen => 'කාන්තා මගීන් පමණි';

  @override
  String get ridePrice => 'එක් ආසනයකට ඔබේ මිල';

  @override
  String get ridePriceHelp =>
      'ගමන පළ කිරීමට පෙර මිල පරීක්ෂා කරන්න. පසුව එය වෙනස් කළ නොහැක.';

  @override
  String get ridePriceFixed => 'ඔබ ගෙවූ පසු මිල වෙනස් නොවේ.';

  @override
  String get ridePricePlan => 'දැනටමත් පළ කළ දිනවල මිල වෙනස් නොවේ.';

  @override
  String get ridePublished => 'පළ කර ඇත';

  @override
  String get rideDraftHelp => 'මගීන්ට මේ ගමන තවම නොපෙනේ, කාරයත් වෙන් කර නැත.';

  @override
  String get rideEdit => 'ගමන වෙනස් කරන්න';

  @override
  String get rideSeatsSave => 'ආසන වෙනස් කරන්න';

  @override
  String get rideSkip => 'මේ දිනය මඟ හරින්න';

  @override
  String get rideSkipSure => 'මේ දිනය මඟ හරින්නද? එය නැවත ලබාගත නොහැක.';

  @override
  String get rideSkipped => 'ඔබ මේ දිනය මඟ හරියි';

  @override
  String get rideEnd => 'සතිපතා ගමන අවසන් කරන්න';

  @override
  String get rideEndSure =>
      'මේ සතිපතා ගමන අවසන් කරන්නද? ඉදිරි දින විකිණීමෙන් ඉවත් වේ.';

  @override
  String rideSeatsPrice(String count, String price) {
    return 'ආසන $count, එකක් $price';
  }

  @override
  String rideNotPublished(String reason) {
    return 'පළ කර නැත: $reason';
  }

  @override
  String get rideSomebody => 'මගියා';

  @override
  String get errorRidePast => 'පිටත් වන වේලාව පසු වී ඇත.';

  @override
  String get errorRideClosed => 'මේ දිනයට කාර් බෙදාගැනීම තවම විවෘත නැත.';

  @override
  String get errorRideOwner => 'ඔබ තවම කාර් හිමිකරුවෙකු ලෙස අනුමත කර නැත.';

  @override
  String get errorRideCar => 'මේ කාරය තවම අනුමත කර නැත, නැතහොත් භාවිතයේ නැත.';

  @override
  String get errorRidePapers =>
      'කාරයේ රක්ෂණය හෝ ආදායම් බලපත්‍රය ගමනට පෙර අවසන් වේ.';

  @override
  String get errorRideDriver => 'ඔබේ රියදුරු බලපත්‍රය තවම අනුමත කර නැත.';

  @override
  String get errorRideLicence => 'ඔබේ රියදුරු බලපත්‍රය ගමනට පෙර අවසන් වේ.';

  @override
  String get errorRideAway => 'ඒ වේලාවේ ඔබට නිවාඩු දිනයකි.';

  @override
  String get errorRideBusy => 'ඒ වේලාවේ ඔබට හෝ මේ කාරයට වෙනත් ගමනක් ඇත.';

  @override
  String get errorRideSeats => 'මේ කාරයට මෙතරම් ආසන ලබා දිය නොහැක.';

  @override
  String get errorRideDetour => 'වටරවුම අවසර දුරට වඩා දිගයි.';

  @override
  String get errorRideLow => 'මිල අවසර මිලට වඩා අඩුයි.';

  @override
  String get errorRideHigh => 'මිල අවසර මිලට වඩා වැඩියි.';

  @override
  String get errorRideBack => 'ආපසු ගමන ආරම්භ වන්නේ පැමිණීමෙන් පසුවය.';

  @override
  String get errorRideStops =>
      'නැවතුම් පරීක්ෂා කරන්න. ගමන් පිළිවෙළට, එක් තැනක් එක් වරක්, එතැන නැගීමට හෝ බැසීමට හැකි විය යුතුය.';

  @override
  String errorRideNumber(String from, String to) {
    return '$from සිට $to දක්වා අංකයක් ඇතුළත් කරන්න.';
  }

  @override
  String get errorRideCarNone => 'කාරයක් තෝරන්න.';

  @override
  String get errorRideUnregistered => 'පළමුව කාර් හිමිකරු ලියාපදිංචිය එවන්න.';

  @override
  String get rideTitle => 'ඔබේ මාර්ගයේ කාරයක් බෙදාගන්න';

  @override
  String get rideFind => 'කාරයක් සොයන්න';

  @override
  String rideCount(String people, String count) {
    return '$people දෙනෙකුට ඉඩ ඇති කාර්: $count';
  }

  @override
  String get rideNoneFound => 'මේ දිනයේ හිස් ආසන ඇති කාර් නැත';

  @override
  String get rideNoneHelp => 'වෙනත් දිනයක් බලන්න, නැතහොත් වෑන් රථයක් සොයන්න.';

  @override
  String get rideNoneFiltered => 'මේ පෙරහන්වලට ගැළපෙන කාරයක් නැත';

  @override
  String get rideClosedTitle => 'කාර් බෙදාගැනීම ළඟදීම විවෘත වේ';

  @override
  String get rideClosedHelp => 'ඔබට තවම කාරයක් වෙන් කළ නොහැක.';

  @override
  String get rideVanInstead => 'ඒ වෙනුවට වෑන් ආසනයක් වෙන් කරන්න';

  @override
  String rideSeatsLeft(String free, String count) {
    return 'ආසන $count න් $free ක් ඉතිරියි';
  }

  @override
  String rideOwnerPhoto(String name) {
    return '$name ගේ ඡායාරූපය';
  }

  @override
  String get rideInCar => 'කාරය තුළ';

  @override
  String rideSince(String date) {
    return '$date සිට බෙදාගනී';
  }

  @override
  String get rideCheckedByUs => 'අප පරීක්ෂා කළ දේ';

  @override
  String get rideCheckedList =>
      'අනන්‍යතාව, රියදුරු බලපත්‍රය, වාහන රක්ෂණය සහ ආදායම් බලපත්‍රය';

  @override
  String get ridePrivate =>
      'මෙය පෞද්ගලික කාරයකි, කුලී රථයක් නොවේ. හිමිකරු කෙසේ වුවත් මේ ගමන යයි.';

  @override
  String rideBagsEach(String count) {
    return 'එක් අයෙකුට $count';
  }

  @override
  String rideBagsKg(String count, String kg) {
    return 'එක් අයෙකුට $count, එකක් කි.ග්‍රෑ. $kg';
  }

  @override
  String get rideLuggage => 'ගමන් මලු';

  @override
  String rideBackToAll(String day) {
    return '$day දින සියලු කාර්';
  }

  @override
  String get rideGone => 'මේ ගමන තවදුරටත් වෙන් කළ නොහැක. වෙනත් කාරයක් සොයන්න.';

  @override
  String get rideKept => 'ලබා ගත නොහැක';

  @override
  String get rideSeatFree => 'ලබා ගත හැක';

  @override
  String get rideSeatPending => 'පොරොත්තුවෙන්';

  @override
  String get rideSeatColours => 'වර්ණවල තේරුම';

  @override
  String get rideLadies => 'කාන්තාවන් සඳහා ආසන';

  @override
  String get rideLadiesHelp =>
      'කාන්තාවන්ට පමණක් වෙන් කළ හැකි ආසනය තට්ටු කරන්න. සැමට විවෘත කිරීමට නැවත තට්ටු කරන්න.';

  @override
  String get rideBook => 'මෙම ආසන වෙන් කරන්න';

  @override
  String get rideHoldNote => 'ඔබ ගෙවන අතර මිනිත්තු කිහිපයකට ඔබේ ආසන රඳවා තබයි.';

  @override
  String get rideAllWomenNeeded =>
      'මෙම හිමිකරු රැගෙන යන්නේ කාන්තාවන් පමණි. වෙනත් කාරයක් සොයන්න.';

  @override
  String get rideNames =>
      'මෙම කාරයේ හිමිකරුට පෙනෙන්නේ ගමන් කරන කාන්තාවන් සහ පිරිමින් ගණන පමණි. ගමනට පෙර අපේ කණ්ඩායම හිමිකරුට නම්, අංක සහ ස්ථාන පෙන්වයි.';

  @override
  String get rideFee => 'සේවා ගාස්තුව';

  @override
  String rideBookedCar(String plate, String owner) {
    return 'කාරය $plate, හිමිකරු $owner';
  }

  @override
  String rideCallOwner(String phone) {
    return 'හිමිකරු අමතන්න: $phone';
  }

  @override
  String get rideTicket => 'ඔබේ ටිකට් පත';

  @override
  String get rideTicketShow => 'මගේ ටිකට් පත පෙන්වන්න';

  @override
  String get rideTicketHelp =>
      'මෙය හිමිකරුට පෙන්වන්න. එය එක් වරක් පමණක් වලංගුය. නැගීමට පෙර වාහන අංකය පරීක්ෂා කරන්න.';

  @override
  String get rideBooked => 'මගේ කාර් ගමන්';

  @override
  String get rideBookedNone => 'ඔබ තවම කාරයක් වෙන් කර නැත.';

  @override
  String get rideVanTrips => 'වෑන් වෙන්කිරීම් මගේ ගමන් තුළ ඇත';

  @override
  String rideSold(String booked, String count) {
    return 'ආසන $count න් $booked ක් වෙන් කර ඇත';
  }

  @override
  String get ridePeople => 'මගීන්';

  @override
  String get ridePeopleNone => 'තවම කිසිවෙකු ආසනයකට ගෙවා නැත.';

  @override
  String ridePaying(String count) {
    return 'දැන් කෙනෙකු ගෙවමින් සිටින ආසන: $count';
  }

  @override
  String get errorRideOwn => 'ඔබේම කාරයේ ආසනයක් වෙන් කළ නොහැක.';

  @override
  String get errorRideBarred =>
      'ඔබට දැන් හවුල් කාර් වෙන් කළ නොහැක. අපේ කණ්ඩායමේ පණිවිඩය බලන්න.';

  @override
  String get errorRidePrice => 'මෙම ගමනේ මිල වෙනස්. ගමන නැවත බලන්න.';

  @override
  String get errorRideSold => 'මගීන් දැනටමත් මෙයට වඩා ආසන වෙන් කර ඇත.';

  @override
  String get errorRideKept => 'මගීන් මෙම ගමන ඉල්ලා ඇත, එබැවින් එය එලෙසම පවතී.';

  @override
  String get errorRidePaid =>
      'යමෙකු දැන් ආසනයකට ගෙවුවා. අවලංගු කිරීමට පෙර ගමන නැවත බලන්න.';

  @override
  String get refundOwner => 'ගමන අවලංගු කළා';

  @override
  String get rideRefundShow => 'මුදල් ආපසු ගෙවීම බලන්න';

  @override
  String get rideEarnTitle => 'මගේ කාරයෙන් ලැබෙන ආදායම';

  @override
  String get rideEarnComing => 'ඉදිරි ගමන්';

  @override
  String get rideEarnDone => 'අවසන් වූ ගමන්';

  @override
  String get rideEarnTrips => 'ගමන්';

  @override
  String get rideEarnNone => 'තවම කිසිවෙකු ආසනයකට ගෙවා නැත.';

  @override
  String rideEarnLine(String seats, String fares, String commission) {
    return 'ගෙවූ ආසන: $seats. $fares, කොමිස් $commission අඩු කර';
  }

  @override
  String get rideEarnApart =>
      'කාර් බෙදාගැනීමේ මුදල් වෑන් වෙන්කිරීම් වලින් වෙන්ව තබා ඇත.';

  @override
  String get rideEarnAll => 'සියලු ගෙවීම් බලන්න';

  @override
  String get rideRun => 'ඔබේ ගමන';

  @override
  String get rideRunHelp =>
      'නගින අය සලකුණු කරන්න. ඉන්පසු ගමන අරඹන්න. ඔබ අවසන් කළ ගමනකට පමණක් මුදල් ලැබේ.';

  @override
  String get rideBoard => 'නැග්ගා';

  @override
  String rideBoardWho(String name) {
    return '$name නැග්ගා';
  }

  @override
  String get rideTravelled => 'ගමන් කළා';

  @override
  String get rideAbsentHelp =>
      'සියලු දෙනා ආවා නම් කිසිවෙක් සලකුණු නොකරන්න. නොආ අයට මුදල් ආපසු නොලැබේ.';

  @override
  String get rideStartSure =>
      'දැන් ගමන අරඹන්නද? ඉන්පසු කිසිවෙකුට වෙන් කිරීමට හෝ අවලංගු කිරීමට නොහැක.';

  @override
  String get rideDone => 'ගමන අවසන්';

  @override
  String get rideToFinish => 'මෙම ගමන අවසන් කරන්න';

  @override
  String get errorTicketUsed => 'මෙම ටිකට් පත දැනටමත් පරීක්ෂා කර ඇත.';

  @override
  String get errorTicketWrong => 'මෙය මෙම ගමනේ ටිකට් පතක් නොවේ.';

  @override
  String get errorTicketCancelled => 'මෙම වෙන්කිරීම අවලංගු කර ඇත.';

  @override
  String get errorBoarding =>
      'පිටවීමට පැයකට පෙර සිට ගමන අවසන් වන තුරු ටිකට් පත් පරීක්ෂා කළ හැක.';

  @override
  String get rideUndo => 'නැග්ගේ නැත ලෙස වෙනස් කරන්න';

  @override
  String get rideCamera =>
      'කැමරාව භාවිත කළ නොහැක. දුරකථනයේ සැකසුම් තුළ එයට අවසර දෙන්න, නැතහොත් මගියා නමින් සලකුණු කරන්න.';

  @override
  String get rideTrackShow => 'මෝටර් රථය බලන්න';

  @override
  String get rideTrackTitle => 'ඔබේ මෝටර් රථය එමින් සිටී';

  @override
  String get rideTrackWaiting =>
      'ගමන තවම ආරම්භ වී නැත. හිමිකරු ආරම්භ කළ විට මෝටර් රථය මෙහි පෙනේ.';

  @override
  String get rideTrackNoPlace =>
      'ගමන ආරම්භ වී ඇත. මෝටර් රථයේ ස්ථානය එනතුරු බලා සිටිමු.';

  @override
  String rideTrackLeft(String km) {
    return 'තව කි.මී. $kmක් පමණ';
  }

  @override
  String get rideTrackOnly =>
      'මෝටර් රථය පෙනෙන්නේ මෙම ගමන සිදුවන අතරතුර පමණි. වේලාව ඇස්තමේන්තුවකි, රේඛාව නියම මාර්ගය නොවේ.';

  @override
  String get rideShareHelp =>
      'සබැඳිය ඇති ඕනෑම කෙනෙකුට ගමන අවසන් වන තුරු මෝටර් රථය, මාර්ගය සහ ඔබේ මුල් නම පෙනේ. ඔබේ දුරකථනය හෝ ගෙවීම නොපෙනේ.';

  @override
  String rideFollowTitle(String name, String place) {
    return '$name $place වෙත ගමන් කරමින් සිටී';
  }

  @override
  String get rideFollowOnly =>
      'ගමන අවසන් වූ විට හෝ සබැඳිය නැවැත්වූ විට මෙම පිටුව වැසේ. වේලාව ඇස්තමේන්තුවකි, රේඛාව නියම මාර්ගය නොවේ.';

  @override
  String get rideNextStop => 'ඊළඟ නැවතුම';

  @override
  String get rideKmLeft => 'ඉතිරි දුර';

  @override
  String rideKm(String km) {
    return 'කි.මී. $kmක් පමණ';
  }

  @override
  String get rideArrives => 'ළඟා වන වේලාව, ආසන්නව';

  @override
  String get rideOnlyDuring =>
      'ඔබේ ස්ථානය බෙදාගන්නේ මෙම ගමනේ ආරම්භයේ සිට අවසානය දක්වා පමණි.';

  @override
  String get rideSeen => 'මගීන්ට ඔබව පෙනේ';

  @override
  String get rideUnseen =>
      'ඔබේ මගීන්ට තවම මෝටර් රථය නොපෙනේ. ගමන අතරතුර Android යෙදුම ඔබේ ස්ථානය යවයි.';

  @override
  String get rideGpsWhy => 'මෝටර් රථය කොහේදැයි ඔබේ මගීන්ට පෙනේ.';

  @override
  String get rideGpsOff => 'ඔබේ මගීන්ට මෝටර් රථය නොපෙනේ.';

  @override
  String get safeTitle => 'ආරක්ෂාව';

  @override
  String get safeContactHelp =>
      'ඔබ හදිසි බොත්තම එබූ විට, ගමනේ සබැඳිය සමඟ මේ කෙනාට SMS පණිවිඩයක් යයි.';

  @override
  String get safeContactNone =>
      'තවම කවුරුත් නැහැ. ඔබ විශ්වාස කරන කෙනෙක් එක් කරන්න.';

  @override
  String get safeContactSaved => 'සුරැකුවා';

  @override
  String get safeReport => 'පැමිණිලි හෝ අවහිර කරන්න';

  @override
  String get safeUnsafe => 'අනාරක්ෂිත රිය පැදවීම';

  @override
  String get safeRude => 'අශෝභන හෝ තර්ජනාත්මක';

  @override
  String get safeCar => 'වෙනත් කාර් එකක් හෝ රියදුරෙක්';

  @override
  String get safeMoney => 'වැඩි මුදලක් ඉල්ලුවා';

  @override
  String get safeBlock => 'මේ කෙනා අවහිර කරන්න. එකිනෙකාගේ ගමන් නොපෙනේ.';

  @override
  String get safeBlockPaid => 'ගෙවූ ආසන එලෙසම පවතී.';

  @override
  String get safeSecret => 'පැමිණිලි කළේ කවුදැයි මේ කෙනාට නොපෙනේ.';

  @override
  String get safeSend => 'පැමිණිල්ල යවන්න';

  @override
  String get safeOnlyBlock => 'අවහිර කිරීම පමණයි';

  @override
  String get safeBlocked => 'ඔබ අවහිර කළ අය';

  @override
  String get safeAllow => 'නැවත ඉඩ දෙන්න';

  @override
  String get safeTeam => 'ඔබේ පැමිණිල්ල අපේ කණ්ඩායමට යයි.';

  @override
  String get safeShare => 'මගේ ගමන බෙදාගන්න';

  @override
  String get rateTitle => 'ඔබේ ගමන කොහොමද?';

  @override
  String rateStars(String stars) {
    return 'තරු 5න් $stars';
  }

  @override
  String get rate1 => 'ඉතා නරකයි';

  @override
  String get rate2 => 'නරකයි';

  @override
  String get rate3 => 'සාමාන්‍යයි';

  @override
  String get rate4 => 'හොඳයි';

  @override
  String get rate5 => 'විශිෂ්ටයි';

  @override
  String get rateChoose => 'තරු 1 සිට 5 දක්වා තෝරන්න';

  @override
  String get rateMore => 'කැමති නම් අනෙක් අයට තවත් කියන්න';

  @override
  String get rateBoth =>
      'අනෙක් කෙනාත් ඔබව අගයනවා. දෙදෙනාම ලියූ පසු හෝ දින 7කට පසු දෙදෙනාටම සමාලෝචන පෙනෙනවා.';

  @override
  String get rateInstead => 'ඒ වෙනුවට ගැටලුවක් වාර්තා කරන්න';

  @override
  String get rateSend => 'සමාලෝචනය යවන්න';

  @override
  String get rateRide => 'මෙම ගමන අගයන්න';

  @override
  String rateUntil(String time) {
    return '$time දක්වා අගයන්න පුළුවන්.';
  }

  @override
  String get rateMine => 'ඔබේ සමාලෝචනය';

  @override
  String get rateTheirs => 'අනෙක් කෙනා ලියූ දේ';

  @override
  String get rateTheirsNone => 'ඔබට පෙනෙන අනෙක් කෙනාගේ සමාලෝචනයක් නැහැ.';

  @override
  String get rateOver =>
      'දැන් මෙම ගමන අගයන්න බැහැ. ගමනෙන් පසු දින 7ක් දක්වා පුළුවන්.';

  @override
  String get rateWritten => 'ඔබ දැනටමත් මෙම ගමන අගයා ඇත.';

  @override
  String get rateReviews => 'සමාලෝචන';

  @override
  String rateFrom(String average, String count) {
    return '$average (සමාලෝචන: $count)';
  }

  @override
  String get rateRating => 'ඇගයීම';

  @override
  String get rateNone => 'තවම සමාලෝචන නැහැ';

  @override
  String get rateTurn => 'ඔබේ වාරය';

  @override
  String rateWho(String name) {
    return '$name අගයන්න';
  }

  @override
  String get rateYours => 'ඔබේ ඇගයීම';

  @override
  String get profileSee => 'හිමිකරු සහ සමාලෝචන බලන්න';

  @override
  String get profileFinished => 'අවසන් කළ ගමන්';

  @override
  String get profileCancelled => 'හිමිකරු අවලංගු කළ ගමන්';

  @override
  String get profileBack => 'මෝටර් රථය වෙත ආපසු';

  @override
  String get rideOffSale =>
      'අපි මෙම ගමන විකිණීම නැවැත්තුවා. වෙන් කළ මගීන්ගේ ආසන එලෙසම පවතී.';

  @override
  String get rideStopped =>
      'අපි මෙම ගමන අවලංගු කළා. මගීන්ට ගෙවූ සියල්ල ආපසු ලැබේ.';

  @override
  String get rideOffSalePill => 'විකිණීම නවතා ඇත';

  @override
  String get msgOwner => 'හිමිකරු සම්බන්ධ කර ගන්න';

  @override
  String get msgPassenger => 'මගියා සම්බන්ධ කර ගන්න';

  @override
  String msgCall(String phone) {
    return '$phone අමතන්න';
  }

  @override
  String get msgHelp =>
      'ඔබ දෙදෙනාට එකිනෙකාගේ දුරකථන අංකය පෙනෙන්නේ වෙන්කිරීමෙන් පසු ගමන අවසන් වන තුරු පමණි.';

  @override
  String get msgNone => 'තවම පණිවිඩ නැත';

  @override
  String get msgText => 'පණිවිඩය';

  @override
  String get errorMsgClosed => 'ඔබට තවදුරටත් එකිනෙකාට ලිවිය නොහැක.';

  @override
  String get errorMsgMany =>
      'ඔබ පණිවිඩ ඉතා බොහෝ ගණනක් ලියා ඇත. කරුණාකර අමතන්න.';

  @override
  String get askPlace => 'වෙනත් ස්ථානයක්';

  @override
  String get askPlaceLink => 'වෙනත් ස්ථානයක් ඉල්ලන්න';

  @override
  String askPlaceHelp(String km) {
    return 'වෙන් කිරීමට පෙර වෙනත් ස්ථානයක නවත්වන ලෙස හිමිකරුගෙන් ඉල්ලන්න. ගමන වැඩිම වශයෙන් කි.මී. $km කින් දිගු විය හැක.';
  }

  @override
  String get askPlaceOn => 'එතැනින් නගිනවා';

  @override
  String get askPlaceOff => 'එතැනින් බහිනවා';

  @override
  String get askPlaceSend => 'හිමිකරුගෙන් ඉල්ලන්න';

  @override
  String get askPlaceSent => 'පිළිතුරක් බලාපොරොත්තුවෙන්';

  @override
  String get askPlaceYes => 'මෝටර් රථය එහි නවතියි';

  @override
  String get askPlaceNo => 'හිමිකරු එකඟ වුණේ නැහැ';

  @override
  String askPlaceMore(String km, String minutes) {
    return 'තව කි.මී. $km ක් සහ මිනිත්තු $minutes ක් පමණ';
  }

  @override
  String get askPlaceUse => 'මෙම ස්ථානය සමඟ වෙන් කරන්න';

  @override
  String get askPlaceOwner => 'මගීන් වෙනත් ස්ථානයක් ඉල්ලයි';

  @override
  String askPlaceWhoOn(String name) {
    return '$name මෙතැනින් නගින්න කැමතියි';
  }

  @override
  String askPlaceWhoOff(String name) {
    return '$name මෙතැනින් බහින්න කැමතියි';
  }

  @override
  String get askPlaceAdd => 'ස්ථානයක් එක් කරන්න';

  @override
  String get askPlaceTimes => 'අනෙක් නැවතුම්වල වේලාවන් වෙනස් වෙන්නේ නැහැ.';

  @override
  String get errorPlaceFar => 'මෙම ස්ථානය මෝටර් රථයේ මාර්ගයෙන් ඉතා දුරයි.';

  @override
  String get errorPlaceThere => 'මෝටර් රථය දැනටමත් එහි නවතියි.';

  @override
  String get errorPlaceAsked => 'ඔබ දැනටමත් මෙම ස්ථානය ඉල්ලා ඇත.';

  @override
  String get errorPlaceMany => 'එක් ගමනකට ස්ථාන තුනක් ඉල්ලිය හැක.';

  @override
  String get errorPlaceAnswered => 'මෙම ඉල්ලීමට දැනටමත් පිළිතුරක් ඇත.';

  @override
  String dashHello(String name) {
    return 'ආයුබෝවන්, $name';
  }

  @override
  String get dashNext => 'ඊළඟ ගමන';

  @override
  String get dashNone => 'තවම ගමනක් සැලසුම් කර නැත.';

  @override
  String get dashPayout => 'ඊළඟ ගෙවීම';

  @override
  String dashPaperEnds(String paper, String day) {
    return '$paper: $day දින අවසන් වේ. ඊට පෙර අලුත් එක එවන්න.';
  }

  @override
  String dashPaperOver(String paper, String day) {
    return '$paper: $day දින අවසන් විය. අලුත් එක දැන් එවන්න.';
  }

  @override
  String get rideDays => 'රථ ඇති දින';

  @override
  String rideDayCars(String count) {
    return 'රථ: $count';
  }

  @override
  String rideDayFrom(String price) {
    return '$price සිට';
  }

  @override
  String get rideVia => 'අතරමග නැවතුම, අවශ්‍ය නම්';

  @override
  String get rideViaRemove => 'මෙම නැවතුම නැතිව';

  @override
  String get rideBagsNeeded => 'විශාල බෑග්';
}
