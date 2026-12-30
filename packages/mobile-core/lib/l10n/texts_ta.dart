// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class TextsTa extends Texts {
  TextsTa([String locale = 'ta']) : super(locale);

  @override
  String get appPassenger => 'பயணி';

  @override
  String get appOwner => 'உரிமையாளர்';

  @override
  String get appAdmin => 'நிர்வாகம்';

  @override
  String get appDriver => 'ஓட்டுநர்';

  @override
  String get language => 'மொழி';

  @override
  String get navigation => 'முதன்மை பட்டி';

  @override
  String get skipToContent => 'உள்ளடக்கத்திற்குச் செல்க';

  @override
  String get home => 'முகப்பு';

  @override
  String get passengerWelcome =>
      'ஒரு இருக்கையைப் பகிருங்கள், தினசரி வேனில் பயணியுங்கள் அல்லது முழு வேனையும் வாடகைக்கு எடுங்கள்';

  @override
  String get ownerWelcome =>
      'உங்கள் வாகனங்கள், ஓட்டுநர்கள் மற்றும் பயணங்களை நிர்வகியுங்கள்';

  @override
  String get adminWelcome => 'சந்தையை நிர்வகியுங்கள்';

  @override
  String get driverWelcome => 'உங்கள் பயணங்களும் பயணிகளும்';

  @override
  String get comingSoon =>
      'இந்தச் சேவை உருவாக்கப்பட்டு வருகிறது. வசதிகள் தயாரானதும் இங்கே தோன்றும்.';

  @override
  String get serviceStatus => 'சேவை நிலை';

  @override
  String get statusChecking => 'இணைப்பு சரிபார்க்கப்படுகிறது';

  @override
  String get statusOnline => 'இணைக்கப்பட்டுள்ளது';

  @override
  String get statusOffline =>
      'சேவையை அணுக முடியவில்லை. உங்கள் இணைய இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.';

  @override
  String get tryAgain => 'மீண்டும் முயற்சிக்கவும்';

  @override
  String get loading => 'ஏற்றப்படுகிறது';

  @override
  String get errorTitle => 'ஏதோ தவறு நடந்துவிட்டது';

  @override
  String get errorBody =>
      'மீண்டும் முயற்சிக்கவும். தொடர்ந்து நடந்தால் உதவி மையத்தைத் தொடர்புகொள்ளவும்.';

  @override
  String get notFoundTitle => 'பக்கம் கிடைக்கவில்லை';

  @override
  String get notFoundBody =>
      'பக்கம் இடம் மாறியிருக்கலாம் அல்லது இணைப்பு தவறாக இருக்கலாம்.';

  @override
  String get goHome => 'முகப்புப் பக்கத்திற்குச் செல்க';

  @override
  String get signIn => 'உள்நுழைக';

  @override
  String get signInOrRegister => 'உள்நுழைக அல்லது பதிவு செய்க';

  @override
  String get signOut => 'வெளியேறுக';

  @override
  String get phoneTitle => 'உங்கள் கைபேசி எண் என்ன?';

  @override
  String get phoneHelp =>
      '6 இலக்கக் குறியீட்டை SMS மூலம் அனுப்புவோம். புதிய எண்களுக்குக் கணக்கு தானாக உருவாகும்.';

  @override
  String get phoneNumber => 'கைபேசி எண்';

  @override
  String get sendCode => 'குறியீட்டை அனுப்புக';

  @override
  String get codeTitle => 'குறியீட்டை உள்ளிடுக';

  @override
  String codeSentTo(String phone) {
    return '$phone என்ற எண்ணுக்கு அனுப்பப்பட்டது';
  }

  @override
  String get changeNumber => 'எண்ணை மாற்றுக';

  @override
  String get codeLabel => '6 இலக்கக் குறியீடு';

  @override
  String codeWait(String seconds) {
    return '$seconds வினாடிகளில் புதிய குறியீட்டைக் கேட்கலாம்.';
  }

  @override
  String get codeAgain => 'புதிய குறியீட்டை அனுப்புக';

  @override
  String get confirm => 'உறுதிப்படுத்துக';

  @override
  String get errorPhone =>
      'இலங்கைக் கைபேசி எண்ணை உள்ளிடுக, உதாரணம் 077 123 4567.';

  @override
  String get errorCode => 'குறியீடு தவறானது அல்லது காலாவதியானது.';

  @override
  String get errorTooMany =>
      'அதிக முயற்சிகள். சற்றுக் காத்திருந்து மீண்டும் முயலவும்.';

  @override
  String get errorSms =>
      'இப்போது SMS அனுப்ப முடியவில்லை. பின்னர் மீண்டும் முயலவும்.';

  @override
  String get errorSuspended =>
      'இந்தக் கணக்கு இடைநிறுத்தப்பட்டுள்ளது. ஆதரவுக் குழுவைத் தொடர்பு கொள்ளவும்.';

  @override
  String get errorConnection => 'சேவையை அணுக முடியவில்லை. மீண்டும் முயலவும்.';

  @override
  String get account => 'எனது கணக்கு';

  @override
  String get accountName => 'உங்கள் பெயர்';

  @override
  String get accountLanguage => 'செய்திகளுக்கான மொழி';

  @override
  String get save => 'சேமிக்க';

  @override
  String get saved => 'சேமிக்கப்பட்டது';

  @override
  String get errorName => 'உங்கள் பெயரை உள்ளிடுக.';

  @override
  String get checkDraft => 'இன்னும் அனுப்பவில்லை';

  @override
  String get checkPending => 'சரிபார்க்கப்படுகிறது';

  @override
  String get checkMoreInfo => 'திருத்தவும்';

  @override
  String get checkVerified => 'சரிபார்க்கப்பட்டது';

  @override
  String get checkRejected => 'ஏற்கப்படவில்லை';

  @override
  String get checkSuspended => 'இடைநிறுத்தப்பட்டது';

  @override
  String get paperNeeded => 'தேவை';

  @override
  String get paperReceived => 'கிடைத்தது';

  @override
  String get paperAccepted => 'அங்கீகரிக்கப்பட்டது';

  @override
  String get paperRejected => 'மீண்டும் அனுப்பவும்';

  @override
  String get paperExpired => 'காலாவதியானது';

  @override
  String get paperUpload => 'பதிவேற்று';

  @override
  String get paperReplace => 'புதியதை அனுப்பு';

  @override
  String paperEnds(String date) {
    return '$date அன்று முடிகிறது';
  }

  @override
  String get paperEndDate => 'முடியும் தேதி';

  @override
  String get docLicenceFront => 'ஓட்டுநர் உரிமம், முன்பக்கம்';

  @override
  String get docLicenceBack => 'ஓட்டுநர் உரிமம், பின்பக்கம்';

  @override
  String get docPhoto => 'உங்கள் புகைப்படம்';

  @override
  String get docOther => 'வேறு ஆவணம்';

  @override
  String get sendForCheck => 'சரிபார்க்க அனுப்பு';

  @override
  String get fullName => 'முழுப் பெயர்';

  @override
  String get licenceNumber => 'ஓட்டுநர் உரிம எண்';

  @override
  String driverAdded(String company) {
    return '$company உங்களைச் சேர்த்துள்ளது';
  }

  @override
  String get driverNoCompany =>
      'இந்த எண்ணை எந்த நிறுவனமும் இன்னும் சேர்க்கவில்லை';

  @override
  String get driverNoCompanyHelp =>
      'உங்கள் மொபைல் எண்ணைச் சேர்க்க உங்கள் நிறுவனத்திடம் கேளுங்கள். பிறகு இங்கே வாருங்கள்.';

  @override
  String get driverJoinNote =>
      'இது உங்கள் சொந்த உள்நுழைவு. கட்டணம் நிறுவனத்திற்குச் செல்லும், எனவே இங்கே வங்கிக் கணக்கு தேவையில்லை.';

  @override
  String get driverPapers => 'உங்கள் ஆவணங்கள்';

  @override
  String get driverJoin => 'சேர்';

  @override
  String get takePhoto => 'புகைப்படம் எடு';

  @override
  String get choosePhoto => 'புகைப்படத்தைத் தேர்ந்தெடு';

  @override
  String get driverChecking =>
      'உங்கள் ஆவணங்களைச் சரிபார்க்கிறோம். அங்கீகரித்த பிறகு நீங்கள் ஓட்டலாம்.';

  @override
  String get driverReady => 'உங்கள் ஆவணங்கள் அங்கீகரிக்கப்பட்டன.';

  @override
  String get daysOff => 'விடுமுறை நாட்கள்';

  @override
  String get daysOffNone => 'எதுவும் இல்லை';

  @override
  String get errorFullName => 'முழுப் பெயரை உள்ளிடவும்.';

  @override
  String get errorLicence => 'உரிமத்தில் உள்ளபடி எண்ணை உள்ளிடவும்.';

  @override
  String get errorLicenceUsed =>
      'இந்த உரிம எண்ணை வேறு ஓட்டுநர் பயன்படுத்துகிறார். சரிபார்க்கவும்.';

  @override
  String get errorEndDate => 'வரவிருக்கும் தேதியை உள்ளிடவும்.';

  @override
  String get errorFileType => 'JPEG அல்லது PNG படம், அல்லது PDF அனுப்பவும்.';

  @override
  String get errorFileLarge => 'கோப்பு மிகப் பெரியது. 10 MB வரை அனுப்பலாம்.';

  @override
  String get errorPapersMissing => 'சில ஆவணங்கள் இன்னும் இல்லை.';

  @override
  String get errorLocked =>
      'இவை சரிபார்க்கப்படுகின்றன அல்லது அங்கீகரிக்கப்பட்டவை. மாற்ற உதவி மையத்தைத் தொடர்பு கொள்ளவும்.';

  @override
  String get yes => 'ஆம்';

  @override
  String get no => 'இல்லை';

  @override
  String get fileOpen => 'முழு அளவில் திற';

  @override
  String get fileFailed => 'கோப்பைக் காட்ட முடியவில்லை.';

  @override
  String get ownDashboard => 'முகப்புப் பலகை';

  @override
  String get ownRegistration => 'எனது பதிவு';

  @override
  String get ownBank => 'வங்கிக் கணக்கு';

  @override
  String get ownVehicles => 'வாகனங்கள்';

  @override
  String get ownDrivers => 'ஓட்டுநர்கள்';

  @override
  String ownHello(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String get ownTodo => 'இன்று நீங்கள் செய்ய வேண்டியவை';

  @override
  String get ownTodoNone => 'உங்களுக்காக எதுவும் காத்திருக்கவில்லை.';

  @override
  String get ownTodoStart => 'உங்கள் நிறுவனம் அல்லது வேனைப் பதிவு செய்யவும்';

  @override
  String get ownTodoCompany => 'உங்கள் பதிவை நிறைவு செய்யவும்';

  @override
  String get ownTodoBank => 'வருமானத்திற்கு வங்கிக் கணக்கைச் சேர்க்கவும்';

  @override
  String get ownTodoFirstVehicle => 'முதல் வாகனத்தைச் சேர்க்கவும்';

  @override
  String ownTodoVehicle(String vehicle) {
    return '$vehicle: நிறைவு செய்து சரிபார்க்க அனுப்பவும்';
  }

  @override
  String ownTodoPaper(String vehicle, String paper, String date) {
    return '$vehicle: $paper $date அன்று முடிகிறது';
  }

  @override
  String ownTodoDriver(String vehicle) {
    return '$vehicle க்கு ஓட்டுநர் இல்லை';
  }

  @override
  String get ownOpen => 'திற';

  @override
  String get ownTripsLater =>
      'பயணங்களும் முன்பதிவுகளும் தயாரானதும் இங்கே தோன்றும்.';

  @override
  String get ownRegisterTitle =>
      'உங்கள் நிறுவனம் அல்லது வேனைப் பதிவு செய்யவும்';

  @override
  String get ownDetails => 'உங்கள் விவரங்கள்';

  @override
  String get ownWho => 'வாகனங்களின் உரிமையாளர் யார்?';

  @override
  String get ownPrivate => 'நான், தனிநபராக';

  @override
  String get ownBusiness => 'பதிவு செய்யப்பட்ட நிறுவனம்';

  @override
  String get ownNameHint => 'அடையாள அட்டையில் உள்ள முழுப் பெயர்';

  @override
  String get ownBusinessName => 'நிறுவனத்தின் பெயர்';

  @override
  String get ownBusinessNumber => 'வணிகப் பதிவு எண்';

  @override
  String get ownIdentityNumber => 'அடையாள அட்டை எண்';

  @override
  String get ownAddress => 'முகவரி';

  @override
  String get ownTown => 'நகரம்';

  @override
  String get ownPhone => 'தொலைபேசி';

  @override
  String get ownPapers => 'தேவையான ஆவணங்கள்';

  @override
  String get docIdentityFront => 'அடையாள அட்டை, முன்பக்கம்';

  @override
  String get docIdentityBack => 'அடையாள அட்டை, பின்பக்கம்';

  @override
  String get docBusiness => 'வணிகப் பதிவு';

  @override
  String get docAddress => 'முகவரிச் சான்று, 3 மாதத்திற்குள்';

  @override
  String get docBankProof => 'வங்கிப் புத்தகம் அல்லது அறிக்கை';

  @override
  String get ownOneAccount => 'ஒரே நிறுவனக் கணக்கு';

  @override
  String get ownOneAccountHelp =>
      'உங்களிடம் உள்ள எல்லா வேன்களையும் சேர்க்கவும். ஒவ்வொரு வேனுக்கும் சொந்த ஓட்டுநர், உள்நுழைவு, அட்டவணை உண்டு. எல்லா வருமானமும் ஒரே நிறுவன வங்கிக் கணக்கிற்குச் செல்லும்.';

  @override
  String get ownChecking =>
      'உங்கள் பதிவைச் சரிபார்க்கிறோம். இதற்கிடையில் வேன்களையும் ஓட்டுநர்களையும் சேர்க்கலாம்.';

  @override
  String get ownFromUs => 'எங்களிடமிருந்து செய்தி';

  @override
  String get ownBankTitle => 'உங்கள் வருமானத்தை அனுப்பும் இடம்';

  @override
  String get ownBankName => 'வங்கி';

  @override
  String get ownBankChoose => 'வங்கியைத் தேர்ந்தெடுக்கவும்';

  @override
  String get ownBranch => 'கிளை';

  @override
  String get ownBranchCode => 'கிளைக் குறியீடு, 3 இலக்கங்கள்';

  @override
  String get ownAccountNumber => 'கணக்கு எண்';

  @override
  String get ownHolder => 'கணக்கில் உள்ள பெயர்';

  @override
  String get ownHolderHint =>
      'கணக்கு உங்கள் பெயரில் அல்லது நிறுவனத்தின் பெயரில் இருக்க வேண்டும்.';

  @override
  String get ownPayouts => 'கொடுப்பனவுகள்';

  @override
  String get ownPayoutsHelp =>
      'அங்கீகரிக்கப்படாத கணக்கிற்குப் பணம் அனுப்பப்படாது. பயணங்களுடன் கொடுப்பனவுகள் தொடங்கும்.';

  @override
  String get ownBankChange => 'பிறகு மாற்றினால்';

  @override
  String get ownBankChangeHelp =>
      'உங்களுக்கு SMS அனுப்பி, புதிய கணக்கை முதலில் சரிபார்ப்போம். அதுவரை பழைய கணக்கிற்கே பணம் செல்லும்.';

  @override
  String ownBankEnding(String bank, String digits) {
    return '$bank, $digits என முடியும்';
  }

  @override
  String get ownVehicleAdd => 'வாகனத்தைச் சேர்';

  @override
  String get ownVehicleNone => 'இன்னும் வாகனங்கள் இல்லை.';

  @override
  String ownSeatsVerified(String count) {
    return '$count சரிபார்க்கப்பட்ட இருக்கைகள்';
  }

  @override
  String get ownSeatsNotVerified => 'இருக்கைகள் இன்னும் சரிபார்க்கப்படவில்லை';

  @override
  String ownDriverIs(String name) {
    return 'ஓட்டுநர்: $name';
  }

  @override
  String get ownNoDriver => 'இன்னும் ஓட்டுநர் இல்லை';

  @override
  String get ownBrand => 'பிராண்ட்';

  @override
  String get ownModel => 'மாடல்';

  @override
  String get ownVariant => 'மாடல் குறியீடு';

  @override
  String get ownChoose => 'தேர்ந்தெடுக்கவும்';

  @override
  String get ownYear => 'ஆண்டு';

  @override
  String get ownPlate => 'பதிவு எண்';

  @override
  String get ownSeats => 'பதிவுப் புத்தகத்தில் உள்ள பயணிகள் இருக்கைகள்';

  @override
  String get ownSeatsHint =>
      'ஓட்டுநரைச் சேர்க்க வேண்டாம். மாடலில் இருந்து இருக்கைகள் தெரியாது, எனவே உங்கள் பதிவிலிருந்து படிப்போம்.';

  @override
  String get ownAc => 'குளிரூட்டப்பட்டது';

  @override
  String get ownLuggage => 'வைக்கக்கூடிய பெரிய பைகள்';

  @override
  String get ownColour => 'நிறம்';

  @override
  String get ownFeatures => 'வசதிகள்';

  @override
  String get ownEdit => 'விவரங்களைத் திருத்து';

  @override
  String get ownCancel => 'ரத்து செய்';

  @override
  String get ownVehicleDetails => 'விவரங்கள்';

  @override
  String get ownWhoDrives => 'இந்த வேனை யார் ஓட்டுகிறார்?';

  @override
  String ownMainDriver(String date) {
    return '$date முதல் முதன்மை ஓட்டுநர்';
  }

  @override
  String ownBackupDriver(String date) {
    return '$date முதல் மாற்று ஓட்டுநர்';
  }

  @override
  String ownFromDate(String date) {
    return '$date முதல்';
  }

  @override
  String get ownEarlierDrivers => 'முந்தைய ஓட்டுநர்கள்';

  @override
  String ownDates(String from, String until) {
    return '$from முதல் $until வரை';
  }

  @override
  String get ownDriver => 'ஓட்டுநர்';

  @override
  String get ownFirstDay => 'தொடக்க நாள்';

  @override
  String get ownSetMain => 'முதன்மை ஓட்டுநராக்கு';

  @override
  String get ownSetBackup => 'மாற்று ஓட்டுநராகச் சேர்';

  @override
  String get ownEnd => 'முடி';

  @override
  String get ownAddDriverFirst => 'முதலில் ஓட்டுநரைச் சேர்க்கவும்.';

  @override
  String get ownVehiclePapers => 'ஆவணங்கள்';

  @override
  String get docRegistration => 'வாகனப் பதிவு';

  @override
  String get docInsurance => 'காப்புறுதி';

  @override
  String get docRevenue => 'வருமான உரிமம்';

  @override
  String get docFitness => 'தகுதிச் சான்றிதழ்';

  @override
  String get docPermit => 'பயணிகள் அனுமதி';

  @override
  String get ownPhotos => 'புகைப்படங்கள்';

  @override
  String get viewFront => 'முன்பக்கம்';

  @override
  String get viewBack => 'பின்பக்கம்';

  @override
  String get viewLeft => 'இடது பக்கம்';

  @override
  String get viewRight => 'வலது பக்கம்';

  @override
  String get viewInsideFront => 'உள்ளே, முன்பகுதி';

  @override
  String get viewInsideSeats => 'உள்ளே, இருக்கைகள்';

  @override
  String get ownPassengerSeats => 'பயணிகள் இருக்கைகள்';

  @override
  String get ownDeclared => 'நீங்கள் கூறியது';

  @override
  String get ownOnRegistration => 'பதிவில் உள்ளது';

  @override
  String get ownConfirmed => 'நாங்கள் உறுதி செய்தது';

  @override
  String get ownNotYet => 'இன்னும் இல்லை';

  @override
  String get ownSeatLimit => 'உறுதி செய்த எண்ணிக்கைக்கு மேல் விற்க முடியாது.';

  @override
  String get ownLayout => 'இருக்கை அமைப்பு';

  @override
  String get ownLayoutHelp => 'மாற்ற இருக்கையைத் தட்டவும்';

  @override
  String get ownLayoutMove => 'இருக்கைகளை நகர்த்து';

  @override
  String get ownLayoutMoveHelp =>
      'இருக்கையை எடுக்க அதைத் தட்டவும், வைக்க காலியான இடத்தைத் தட்டவும்.';

  @override
  String get ownLayoutDone => 'நகர்த்தல் முடிந்தது';

  @override
  String get seatNormal => 'சாதாரண';

  @override
  String get seatLadies => 'பெண்கள்';

  @override
  String get seatClosed => 'மூடியது';

  @override
  String get seatDriver => 'ஓட்டுநர்';

  @override
  String seatEmpty(String row, String column) {
    return 'காலியான இடம், வரிசை $row, இடம் $column';
  }

  @override
  String seatName(String label, String kind) {
    return 'இருக்கை $label, $kind';
  }

  @override
  String ownLayoutSum(String count, String ladies) {
    return '$count இருக்கைகள் விற்பனைக்கு, $ladies பெண்களுக்கு';
  }

  @override
  String get ownLayoutSave => 'அமைப்பைச் சேமி';

  @override
  String ownPhotosMissing(String count) {
    return '$count புகைப்படங்கள் இன்னும் இல்லை.';
  }

  @override
  String get ownInUse => 'பயன்பாட்டில்';

  @override
  String get ownNotInUse => 'கிடைக்காது';

  @override
  String get ownPause => 'தற்காலிகமாக நிறுத்து';

  @override
  String get ownUseAgain => 'மீண்டும் பயன்படுத்து';

  @override
  String get ownRetire => 'இந்த வாகனத்தை விற்றுவிட்டேன்';

  @override
  String ownRetireSure(String vehicle) {
    return '$vehicle ஐ உங்கள் நிறுவனத்திலிருந்து நீக்கவா? அதன் வரலாறு வைக்கப்படும்.';
  }

  @override
  String get ownRemove => 'நீக்கு';

  @override
  String get ownVehicleChecking =>
      'இந்த வாகனத்தைச் சரிபார்க்கிறோம். இருக்கைகளை உறுதி செய்த பிறகு பயணங்களை வெளியிடலாம்.';

  @override
  String get ownRenewal => 'புதிய ஆவணங்கள் சரிபார்க்கப்படுகின்றன';

  @override
  String get ownDriverList => 'ஒவ்வொரு வேனுக்கும் ஒரு ஓட்டுநர் கணக்கு';

  @override
  String get ownDriverNone => 'இன்னும் ஓட்டுநர்கள் இல்லை.';

  @override
  String ownDriverYou(String name) {
    return '$name (நீங்கள்)';
  }

  @override
  String get ownVan => 'வேன்';

  @override
  String get ownLicence => 'உரிமம்';

  @override
  String get ownState => 'நிலை';

  @override
  String get ownNone => 'இல்லை';

  @override
  String get ownInvited => 'அழைக்கப்பட்டார்';

  @override
  String get ownCanDrive => 'ஓட்டலாம்';

  @override
  String get ownCannotDrive => 'இன்னும் ஓட்ட முடியாது';

  @override
  String get ownAway => 'விடுமுறையில்';

  @override
  String get ownLeft => 'நிறுவனத்தை விட்டு வெளியேறினார்';

  @override
  String get ownDriverAdd => 'ஓட்டுநரைச் சேர்';

  @override
  String get ownInvite => 'SMS மூலம் அழைப்பு அனுப்பு';

  @override
  String get ownInviteHelp =>
      'ஓட்டுநர் தமது தொலைபேசியில் உள்நுழைந்து உரிமத்தை அனுப்புவார். அவர்கள் பயணங்களையும் பயணிகளையும் பார்ப்பார்கள், நிறுவனத்தின் பணத்தை அல்ல.';

  @override
  String get ownIDrive => 'நானே ஓட்டுகிறேன்';

  @override
  String get ownIDriveHelp =>
      'உங்கள் எண்ணுடன் உங்களைச் சேர்த்து உரிமத்தை இங்கே அனுப்பவும்.';

  @override
  String get ownLeaveAdd => 'விடுமுறை சேர்';

  @override
  String get ownLeaveFrom => 'முதல் நாள்';

  @override
  String get ownLeaveTo => 'கடைசி நாள்';

  @override
  String get ownDriverRemove => 'ஓட்டுநரை நீக்கு';

  @override
  String ownDriverRemoveSure(String name) {
    return '$name ஐ நீக்கவா? பிறகு அவர் வேறு நிறுவனத்தில் வேலை செய்யலாம்.';
  }

  @override
  String get ownManage => 'நிர்வகி';

  @override
  String get errorNeeded => 'இதை நிரப்பவும்.';

  @override
  String get errorIdentity =>
      '12 இலக்கங்கள், அல்லது 9 இலக்கங்களும் V அல்லது X உம் உள்ளிடவும்.';

  @override
  String get errorDigits => 'இலக்கங்களை மட்டும் உள்ளிடவும்.';

  @override
  String get errorPlate => 'தகட்டில் உள்ளபடி உள்ளிடவும், உதாரணம் PA-1234.';

  @override
  String get errorPlateUsed =>
      'இந்த வாகனம் ஏற்கனவே பதிவாகியுள்ளது. இது உங்களுடையதென்றால் உதவி மையத்தைத் தொடர்பு கொள்ளவும்.';

  @override
  String get errorYear => '1950 முதல் அடுத்த ஆண்டு வரை உள்ளிடவும்.';

  @override
  String get errorSeats => '1 முதல் 60 வரை உள்ளிடவும்.';

  @override
  String get errorDriverTaken =>
      'இந்த எண் ஏற்கனவே இங்கே அல்லது வேறு நிறுவனத்தில் ஓட்டுநராக உள்ளது.';

  @override
  String get errorDriverBusy =>
      'இவர் அந்த நேரத்தில் வேறு வாகனத்தின் முதன்மை ஓட்டுநர்.';

  @override
  String get errorDriverUnavailable =>
      'இந்த ஓட்டுநர் இடைநிறுத்தப்பட்டுள்ளார் அல்லது வெளியேறிவிட்டார்.';

  @override
  String get errorDates => 'இரண்டு தேதிகளையும் சரிபார்க்கவும்.';

  @override
  String get errorLeave =>
      'இந்த நாட்களில் சிலவற்றில் ஓட்டுநர் ஏற்கனவே விடுமுறையில் உள்ளார்.';

  @override
  String get errorPicture =>
      'இந்தப் படத்தைப் படிக்க முடியவில்லை. வேறு படத்தை முயற்சிக்கவும்.';

  @override
  String get errorBankWaiting =>
      'உங்கள் கடைசி வங்கிக் கணக்கை இன்னும் சரிபார்க்கிறோம்.';

  @override
  String get errorCompanySuspended =>
      'இந்த நிறுவனம் இடைநிறுத்தப்பட்டுள்ளது. உதவி மையத்தைத் தொடர்பு கொள்ளவும்.';

  @override
  String get errorManySeats =>
      'இந்த வாகனத்தில் அனுமதிக்கப்பட்டதை விட அதிக இருக்கைகள் உள்ளன.';

  @override
  String get ownAddVans =>
      'நீங்கள் கார் பகிர்வுக்காகப் பதிவு செய்துள்ளீர்கள். வேன்களையும் வழங்க, உங்கள் விவரங்களைத் திருத்தி முகவரியைச் சேர்த்து அதற்கான சான்றை அனுப்புங்கள். பிறகு உங்கள் பதிவை மீண்டும் சரிபார்ப்போம்.';

  @override
  String get shareCar => 'உங்கள் காரைப் பகிருங்கள்';

  @override
  String get shareTitle =>
      'எப்படியும் அந்த வழியில் போகிறீர்களா? உங்கள் காரைப் பகிருங்கள்.';

  @override
  String get shareNeeds => 'உங்களுக்குத் தேவையானவை';

  @override
  String get shareYou => 'நீங்கள்';

  @override
  String get shareNeedsYou => 'அடையாள அட்டை, ஓட்டுநர் உரிமம்';

  @override
  String get shareYourCar => 'உங்கள் கார்';

  @override
  String get shareNeedsCar =>
      'பதிவுச் சான்றிதழ், வாகனக் காப்பீடு, வருவாய் உரிமம்';

  @override
  String get shareForPayouts => 'பணம் பெற';

  @override
  String get shareNeedsBank => 'உங்கள் சொந்த வங்கிக் கணக்கு';

  @override
  String get shareWeCheck =>
      'ஒவ்வொரு நபரையும் காரையும் நாங்கள் சரிபார்க்கிறோம். இரண்டையும் அனுமதித்த பிறகு பயணங்களை வெளியிடலாம்.';

  @override
  String get shareSameLogin =>
      'வேன் முன்பதிவுகளுக்குப் பயன்படுத்தும் அதே உள்நுழைவைப் பயன்படுத்துங்கள்.';

  @override
  String get shareRegister => 'கார் உரிமையாளராகப் பதிவு செய்யுங்கள்';

  @override
  String shareStep(String step) {
    return '4 இல் படி $step';
  }

  @override
  String get shareAbout => 'உங்களைப் பற்றி';

  @override
  String get shareLicence => 'உரிமமும் வங்கியும்';

  @override
  String get shareFeatures => 'கார் வசதிகள்';

  @override
  String get shareEmergency => 'அவசரத் தொடர்பு எண்';

  @override
  String get shareEmergencyHint =>
      'அவசர நிலையில் மட்டுமே இந்த எண்ணை அழைப்போம். பயணிகள் இதைப் பார்க்க மாட்டார்கள்.';

  @override
  String get shareIdentity => 'அடையாள அட்டை';

  @override
  String get shareNextLicence => 'அடுத்து: உரிமமும் வங்கியும்';

  @override
  String get shareNextCar => 'அடுத்து: உங்கள் கார்';

  @override
  String get shareNextFeatures => 'அடுத்து: வசதிகள்';

  @override
  String get shareDrivingLicence => 'ஓட்டுநர் உரிமமும் புகைப்படமும்';

  @override
  String get sharePhotoHint => 'பயணிகள் உங்கள் புகைப்படத்தைப் பார்ப்பார்கள்.';

  @override
  String get shareSeats => 'இருக்கைகள், ஓட்டுநருடன் சேர்த்து';

  @override
  String get shareSeatsHint => 'பதிவுச் சான்றிதழில் உள்ளபடி.';

  @override
  String get shareMoreCars =>
      'பின்னர் மேலும் கார்களைச் சேர்க்கலாம். ஒவ்வொரு காரும் தனித்தனியாகச் சரிபார்க்கப்படும்.';

  @override
  String get shareGears => 'கியர்';

  @override
  String get shareAutomatic => 'ஆட்டோமேட்டிக்';

  @override
  String get shareManual => 'மேனுவல்';

  @override
  String get shareStatus => 'உங்கள் பதிவு';

  @override
  String get shareCarOwner => 'கார் உரிமையாளர்';

  @override
  String get shareApproved =>
      'நீங்கள் கார் உரிமையாளராக அனுமதிக்கப்பட்டுள்ளீர்கள்.';

  @override
  String get shareChecking =>
      'உங்கள் பதிவைச் சரிபார்க்கிறோம். முடிவை இங்கே காட்டுவோம்.';

  @override
  String shareStillNeeded(String parts) {
    return 'இன்னும் தேவை: $parts';
  }

  @override
  String get shareMyCars => 'எனது கார்கள்';

  @override
  String get shareAddCar => 'காரைச் சேர்க்கவும்';

  @override
  String get shareCarPapers => 'காரின் ஆவணங்களும் புகைப்படங்களும்';

  @override
  String shareSeatsOffered(String count) {
    return 'ஒரு பயணத்தில் $count இருக்கைகளை வழங்கலாம்';
  }

  @override
  String get shareInsuranceEnds => 'காப்பீடு முடியும் நாள்';

  @override
  String get shareRevenueEnds => 'வருவாய் உரிமம் முடியும் நாள்';

  @override
  String get shareTripsLater =>
      'பயணங்களை வெளியிடும் வசதி இன்னும் தயாராகவில்லை.';

  @override
  String get shareNoModel => 'எனது மாடல் இங்கே இல்லை';

  @override
  String get shareModelName => 'பிராண்ட், மாடல், ஆண்டு';

  @override
  String get shareModelAsk => 'சேர்க்கும்படி கேளுங்கள்';

  @override
  String get shareModelOpen => 'இதைச் சரிபார்க்கிறோம். பதில் இங்கே தோன்றும்.';

  @override
  String get shareModelAdded =>
      'சேர்க்கப்பட்டது. இப்போது பட்டியலில் தேர்ந்தெடுக்கலாம்.';

  @override
  String get shareModelRefused => 'இந்த மாடலை ஏற்க முடியாது.';
}
