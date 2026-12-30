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
  String get seatNotSold => 'විකිණීමට නැත';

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
  String tripCancelTerms(String hours, String percent) {
    return 'පිටත් වීමට පැය $hoursකට පෙර දක්වා සම්පූර්ණ මුදල ආපසු. ඉන් පසු ගාස්තුවෙන් $percent%. වෑන් රථය පිටත් වූ පසු මුදල් ආපසු නොලැබේ.';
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
  String get whoWoman => 'මෙම ආසනය කාන්තාවකට';

  @override
  String get whoWomanNeeded =>
      'මෙම ආසනය කාන්තාවකට පමණක් වෙන් කළ හැක. කොටුව සලකුණු කරන්න, නැතහොත් වෙනත් ආසනයක් තෝරන්න.';

  @override
  String get whoPrivacy => 'නම් සහ අංක දකින්නේ මෙම ගමනේ සමාගම සහ රියදුරු පමණි.';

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
}
