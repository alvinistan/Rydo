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
  String get ownTripsLater => 'ගමන් සහ වෙන්කිරීම් සූදානම් වූ විට මෙහි දිස්වේ.';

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
  String get seatClosed => 'වසා ඇත';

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
  String get shareTripsLater => 'ගමන් පළ කිරීම තවම සූදානම් නැත.';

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
}
