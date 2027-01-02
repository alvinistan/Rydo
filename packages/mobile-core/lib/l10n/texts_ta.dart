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
  String get placeFind => 'ஊர் அல்லது இடத்தை எழுதவும்';

  @override
  String get placeNoneFound => 'இடம் எதுவும் கிடைக்கவில்லை';

  @override
  String get goHeading => 'எங்கே பயணம் செய்கிறீர்கள்?';

  @override
  String get goSeats => 'இருக்கை முன்பதிவு';

  @override
  String get goVan => 'முழு வேன் வாடகை';

  @override
  String get goCar => 'கார் பகிர்வு';

  @override
  String goSoon(String service) {
    return '$service விரைவில் தொடங்கும்.';
  }

  @override
  String get goSoonHelp => 'இப்போது இருக்கைகளை முன்பதிவு செய்யலாம்.';

  @override
  String get goFrom => 'புறப்படும் இடம்';

  @override
  String get goTo => 'சேரும் இடம்';

  @override
  String get goDate => 'தேதி';

  @override
  String get goPassengers => 'பயணிகள்';

  @override
  String get goFind => 'இருக்கைகளைத் தேடு';

  @override
  String get goDaily => 'தினசரி வேன்களைப் பார்';

  @override
  String get goPlaces => 'இரண்டு வெவ்வேறு இடங்களைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get goTitle => 'ஊருக்குப் போகிறீர்களா? வேனைப் பகிருங்கள்.';

  @override
  String get goIntro =>
      'வேன்கள் பெரும்பாலும் காலியாகத் திரும்புகின்றன. ஒன்றில் இருக்கை பெறுங்கள்.';

  @override
  String get goChecked => 'சரிபார்க்கப்பட்ட வேன்களும் ஓட்டுநர்களும்';

  @override
  String get goCheckedHelp =>
      'ஆவணங்களையும் இருக்கை எண்ணிக்கையையும் முதலில் சரிபார்க்கிறோம்.';

  @override
  String get goPriceStays => 'விலை மாறாது';

  @override
  String get goPriceStaysHelp =>
      'நீங்கள் முன்பதிவு செய்த விலையையே செலுத்துவீர்கள்.';

  @override
  String findCount(String people, String count) {
    return '$people பேருக்கு இடமுள்ள வேன்கள்: $count';
  }

  @override
  String findTitle(String from, String to) {
    return '$from முதல் $to வரை';
  }

  @override
  String get findNone => 'இந்த நாளில் காலி இருக்கைகள் உள்ள வேன்கள் இல்லை';

  @override
  String get findNoneHelp =>
      'உரிமையாளர்கள் பெரும்பாலும் முந்தைய நாள் மாலையில் வெளியிடுவார்கள். வேறு நாளையும் முயற்சிக்கவும்.';

  @override
  String get findNoneFiltered =>
      'இந்த வடிகட்டிகளுக்கு எந்த வேனும் பொருந்தவில்லை';

  @override
  String get findClear => 'வடிகட்டிகளை நீக்கு';

  @override
  String get findFilters => 'வடிகட்டிகள்';

  @override
  String findShow(String count) {
    return 'வேன்களைக் காட்டு: $count';
  }

  @override
  String get findAir => 'குளிரூட்டல்';

  @override
  String get findAc => 'ஏசி';

  @override
  String get findNoAc => 'ஏசி இல்லை';

  @override
  String get findSize => 'வாகன அளவு (பயணிகள் இருக்கைகள்)';

  @override
  String get findBrand => 'நிறுவனத் தயாரிப்பு';

  @override
  String get findComfort => 'வசதிகள்';

  @override
  String get findHighRoof => 'உயர் கூரை';

  @override
  String get findKind => 'பயண வகை';

  @override
  String get findReturn => 'திரும்பும் பயணம்';

  @override
  String get findDaily => 'தினசரி வேன்';

  @override
  String get findPrice => 'ஒரு இருக்கையின் விலை';

  @override
  String get findPriceFrom => 'குறைந்தது, ரூ.';

  @override
  String get findPriceTo => 'அதிகபட்சம், ரூ.';

  @override
  String findSeatsLeft(String count) {
    return 'மீதமுள்ள இருக்கைகள்: $count';
  }

  @override
  String get findPerSeat => 'ஒரு இருக்கைக்கு';

  @override
  String get findVerified => 'சரிபார்க்கப்பட்டது';

  @override
  String findBags(String count) {
    return 'பெரிய பைகள்: $count';
  }

  @override
  String findBack(String day) {
    return '$day அன்று எல்லா வேன்களும்';
  }

  @override
  String seatChoose(String count) {
    return 'தேர்ந்தெடுக்க வேண்டிய இருக்கைகள்: $count';
  }

  @override
  String get seatChooseButton => 'இருக்கைகளைத் தேர்ந்தெடு';

  @override
  String get seatFront => 'வேனின் முன்பக்கம்';

  @override
  String get seatFree => 'காலி';

  @override
  String get seatYours => 'உங்களுடையது';

  @override
  String get seatBooked => 'முன்பதிவானது';

  @override
  String get seatHeld => 'நிறுத்தி வைப்பு';

  @override
  String get seatNotSold => 'கிடைக்காது';

  @override
  String get seatWomen => 'பெண்கள்';

  @override
  String seatOne(String label) {
    return 'இருக்கை $label';
  }

  @override
  String seatMany(String labels) {
    return 'இருக்கைகள் $labels';
  }

  @override
  String get seatNoneChosen => 'இருக்கை தேர்ந்தெடுக்கப்படவில்லை';

  @override
  String get seatHoldNote =>
      'நிறுத்தி வைக்கப்பட்ட இருக்கைக்கு ஒருவர் பணம் செலுத்துகிறார். அது மீண்டும் காலியாகலாம்.';

  @override
  String get seatWomenNote =>
      'பெண்கள் எனக் குறிக்கப்பட்ட இருக்கைகளைப் பெண்களுக்கு மட்டுமே முன்பதிவு செய்யலாம்.';

  @override
  String get seatFirstNote =>
      'இன்னும் யாரும் முன்பதிவு செய்யவில்லை. யாராவது முதலில் முழு வேனையும் வாடகைக்கு எடுத்தால், இந்த இருக்கைகள் விற்பனையில் இருக்காது.';

  @override
  String get tripDetailsTitle => 'பயண விவரங்கள்';

  @override
  String get tripInVan => 'இந்த வேனில்';

  @override
  String tripSeatCount(String count) {
    return 'பயணிகள் இருக்கைகள்: $count';
  }

  @override
  String get tripCancelling => 'ரத்து செய்தல்';

  @override
  String refundStepDays(String days, String percent) {
    return 'புறப்படுவதற்கு $days நாட்கள் அல்லது அதற்கு முன்பு: $percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String refundStepHours(String hours, String percent) {
    return 'புறப்படுவதற்கு $hours மணி நேரம் அல்லது அதற்கு முன்பு: $percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String refundStepLast(String percent) {
    return 'அதன் பின், புறப்படும் வரை: $percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String refundStepAll(String percent) {
    return 'புறப்படும் வரை: $percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String get refundStepNone => 'புறப்பட்ட பின் பணம் திரும்பக் கிடைக்காது.';

  @override
  String cancelNow(String percent, String time) {
    return '$time வரை ரத்து செய்தால் $percent% திரும்பக் கிடைக்கும்.';
  }

  @override
  String get payEachSeat => 'ஒரு இருக்கை';

  @override
  String get payYourSeats => 'உங்கள் இருக்கைகள்';

  @override
  String get payTotal => 'மொத்தம்';

  @override
  String get goOn => 'தொடரவும்';

  @override
  String get stopsTitle => 'ஏறும் மற்றும் இறங்கும் இடம்';

  @override
  String get stopsPickup => 'உங்களை எங்கே ஏற்றிக்கொள்ள வேண்டும்?';

  @override
  String get stopsDropoff => 'எங்கே இறங்குகிறீர்கள்?';

  @override
  String get whoTitle => 'யார் பயணம் செய்கிறார்கள்?';

  @override
  String get whoYou => 'நீங்கள்';

  @override
  String get whoWomanNeeded =>
      'இந்த இருக்கையை ஒரு பெண்ணுக்கு மட்டுமே முன்பதிவு செய்யலாம். வேறு இருக்கையைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get whoPrivacy =>
      'நிறுவனமும் ஓட்டுநரும் எத்தனை பெண்கள், ஆண்கள் பயணிக்கிறார்கள் என்பதை மட்டுமே பார்ப்பார்கள். பயணத்துக்கு முன் எங்கள் குழு பெயர்கள், எண்கள், இடங்களை அவர்களுக்குக் காட்டும்.';

  @override
  String get whoPay => 'பணம் செலுத்தத் தொடரவும்';

  @override
  String get payTitle => 'சரிபார்த்துச் செலுத்தவும்';

  @override
  String payHeld(String time) {
    return 'உங்கள் இருக்கைகள் இன்னும் $time நிமிடங்களுக்கு நிறுத்தி வைக்கப்பட்டிருக்கும்';
  }

  @override
  String payLine(String count, String price) {
    return 'இருக்கைகள்: $count × $price';
  }

  @override
  String get payNoChange =>
      'இந்த விலை மாறாது. கூடுதல் கட்டணத்திற்கு முதலில் உங்கள் ஒப்புதல் தேவை.';

  @override
  String get noticeTitle => 'உங்கள் வேன் மாறலாம்';

  @override
  String get noticeText =>
      'முதலில் பதிவு செய்த வேனுக்குப் போதுமான முன்பதிவுகள் கிடைக்காவிட்டால், உங்கள் முன்பதிவு அதே வழியில் அதே தேதியில் செல்லும் பொருத்தமான வேறு வேனுக்கு மாற்றப்படலாம். உங்களுக்கு முன்கூட்டியே அறிவிக்கப்படும், புதிய வாகன மற்றும் பயண விவரங்களும் வழங்கப்படும்.';

  @override
  String get noticeRight =>
      'அப்படி நடந்தால், நீங்கள் மறுத்துப் பணத்தைத் திரும்பப் பெறலாம் அல்லது வேறு பயணத்தைத் தேர்ந்தெடுக்கலாம்.';

  @override
  String get noticeTick => 'என் வேன் மாறலாம் என்பதைப் புரிந்துகொள்கிறேன்';

  @override
  String payButton(String amount) {
    return '$amount செலுத்து';
  }

  @override
  String get payTick => 'பணம் செலுத்த மேலே உள்ள பெட்டியைத் தேர்வுசெய்யவும்';

  @override
  String get payGiveUp => 'இந்த இருக்கைகளை விட்டுவிடு';

  @override
  String get payNotYet =>
      'இணையவழிப் பணம் செலுத்தல் இன்னும் கிடைக்கவில்லை. நேரம் முடிந்ததும் உங்கள் இருக்கைகள் மீண்டும் விற்பனைக்கு வரும்.';

  @override
  String get payTestTitle => 'சோதனைப் பணம் செலுத்தல்';

  @override
  String get payTestHelp =>
      'இன்னும் எந்தப் பணம் செலுத்தும் நிறுவனமும் இணைக்கப்படவில்லை. பணம் எடுக்கப்படாது. சோதனை எப்படி முடிய வேண்டும் என்பதைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get payTestGood => 'பணம் செலுத்தப்பட்டது';

  @override
  String get payTestBad => 'பணம் செலுத்தல் தோல்வி';

  @override
  String get payFailed =>
      'பணம் செலுத்த முடியவில்லை. எதுவும் எடுக்கப்படவில்லை. மீண்டும் முயற்சிக்கலாம்.';

  @override
  String get payTooLate =>
      'இருக்கைகள் போன பிறகு உங்கள் பணம் வந்தது. பணத்தைத் திருப்பி அனுப்புவோம்.';

  @override
  String get payOver => 'உங்கள் நேரம் முடிந்தது';

  @override
  String get payOverHelp =>
      'இருக்கைகள் மீண்டும் விற்பனைக்கு வந்தன. உங்களிடமிருந்து எதுவும் எடுக்கப்படவில்லை. தொடர மீண்டும் தேர்ந்தெடுக்கவும்.';

  @override
  String get payChooseAgain => 'மீண்டும் இருக்கைகளைத் தேர்ந்தெடு';

  @override
  String get bookedTitle => 'உங்கள் இருக்கைகள் முன்பதிவு செய்யப்பட்டன';

  @override
  String bookedReference(String reference) {
    return 'முன்பதிவு $reference';
  }

  @override
  String bookedVan(String plate, String driver) {
    return 'வேன் $plate, ஓட்டுநர் $driver';
  }

  @override
  String get ticketYours => 'உங்கள் டிக்கெட்டுகள்';

  @override
  String get ticketShow => 'என் டிக்கெட்டுகளைக் காட்டு';

  @override
  String get ticketReady => 'ஏறத் தயார்';

  @override
  String get ticketUsed => 'பயன்படுத்தப்பட்டது';

  @override
  String get ticketPassenger => 'பயணி';

  @override
  String get ticketSeat => 'இருக்கை';

  @override
  String get ticketHelp =>
      'இதை ஓட்டுநரிடம் காட்டவும். இது ஒரு முறை மட்டுமே செல்லும்.';

  @override
  String get mineTitle => 'என் பயணங்கள்';

  @override
  String get mineComing => 'வரவிருப்பவை';

  @override
  String get minePast => 'முந்தையவை';

  @override
  String get mineNone => 'உங்களுக்கு இன்னும் பயணங்கள் இல்லை.';

  @override
  String get minePay => 'இப்போது செலுத்து';

  @override
  String get mineUnpaid => 'இன்னும் செலுத்தவில்லை';

  @override
  String get mineConfirmed => 'உறுதியானது';

  @override
  String get mineCompleted => 'முடிந்தது';

  @override
  String get mineCancelled => 'ரத்தானது';

  @override
  String get mineExpired => 'நேரத்தில் செலுத்தவில்லை';

  @override
  String get mineMissed => 'பயணம் செய்யவில்லை';

  @override
  String get errorSeatTaken =>
      'இந்த இருக்கைகளில் ஒன்று இனி காலியாக இல்லை. வேறு இருக்கையைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorTripGone =>
      'இந்தப் பயணத்தை இனி முன்பதிவு செய்ய முடியாது. வேறு வேனைத் தேடவும்.';

  @override
  String get errorManyUnpaid =>
      'செலுத்தப்படாத வேறு முன்பதிவுகள் உங்களிடம் உள்ளன. முதலில் அவற்றைச் செலுத்தவும் அல்லது விட்டுவிடவும்.';

  @override
  String get errorPassengers => '1 முதல் 20 வரை ஒரு எண்ணை உள்ளிடவும்.';

  @override
  String get findAfternoon => 'பிற்பகல்';

  @override
  String get findEvening => 'மாலை';

  @override
  String get hireFind => 'முழு வேன்களைத் தேடு';

  @override
  String hireTitle(String from, String to) {
    return 'முழு வேன்கள், $from முதல் $to வரை';
  }

  @override
  String hireCount(String count) {
    return 'நிலையான விலையில் முழு வேன்கள்: $count';
  }

  @override
  String get hireNone => 'இந்த நாளில் நிலையான விலையில் முழு வேன் இல்லை';

  @override
  String get hireThePrice => 'முழு வேனுக்கு';

  @override
  String get hireOther => 'வேறு ஏதாவது வேண்டுமா?';

  @override
  String get hireOtherHelp =>
      'உங்கள் நேரம், நிறுத்தங்கள், பைகளைச் சொல்லுங்கள். உரிமையாளர்கள் விலை அனுப்புவார்கள்.';

  @override
  String get hireAsk => 'உரிமையாளர்களிடம் விலை கேளுங்கள்';

  @override
  String get hireOnlyYou => 'உங்கள் குழு மட்டும் பயணிக்கும்';

  @override
  String get hireFirstNote =>
      'இந்த வேனில் இருக்கைகளையும் முன்பதிவு செய்யலாம். முதலில் உறுதியாகும் முன்பதிவே முடிவு செய்யும். எனவே பணம் செலுத்தி உங்களுடையதாக்குங்கள்.';

  @override
  String get hireButton => 'முழு வேனை வாடகைக்கு எடு';

  @override
  String get hireContact => 'ஓட்டுநர் யாரை அழைக்கலாம்?';

  @override
  String get hireVan => 'முழு வேன்';

  @override
  String hirePeople(String count) {
    return '$count பயணிகள்';
  }

  @override
  String hireHeld(String time) {
    return 'இந்த வேன் $time வரை உங்களுக்காக வைக்கப்பட்டுள்ளது';
  }

  @override
  String get hirePayNotYet =>
      'இணையவழிப் பணம் செலுத்துதல் இன்னும் இல்லை. நேரம் முடிந்ததும் வேன் மீண்டும் கிடைக்கும்.';

  @override
  String get hireGiveUp => 'இந்த வேனை விட்டுவிடு';

  @override
  String get hireOverHelp =>
      'வேன் இனி உங்களுக்காக வைக்கப்படவில்லை. உங்களிடமிருந்து பணம் எடுக்கப்படவில்லை.';

  @override
  String get hireBooked => 'உங்கள் வேன் முன்பதிவு செய்யப்பட்டது';

  @override
  String get hireAskTitle => 'தனி வேனைக் கேளுங்கள்';

  @override
  String get hireTime => 'ஏறும் நேரம்';

  @override
  String get hireBags => 'பெரிய பைகள்';

  @override
  String get hireSize => 'வாகன அளவு';

  @override
  String get hireAnySize => 'பொருந்தும் எந்த அளவும்';

  @override
  String get hireAc => 'குளிரூட்டப்பட்டது';

  @override
  String get hireNote => 'உரிமையாளர்கள் அறிய வேண்டியது ஏதாவது?';

  @override
  String get hireSend => 'உரிமையாளர்களுக்கு அனுப்பு';

  @override
  String get hireFree => 'இலவசம். விலையை ஏற்றால் மட்டுமே பணம் செலுத்துவீர்கள்.';

  @override
  String hirePrices(String count) {
    return 'உங்களுக்கான விலைகள்: $count';
  }

  @override
  String hireWaiting(String time) {
    return 'இன்னும் விலை இல்லை. உரிமையாளர்கள் $time வரை பதிலளிக்கலாம்.';
  }

  @override
  String hireValid(String time) {
    return '$time வரை விலையை ஏற்கலாம்.';
  }

  @override
  String get hireAccept => 'ஏற்றுக்கொள்';

  @override
  String get hireIncluded => 'உள்ளடங்கியது';

  @override
  String get hireExtra => 'நீங்கள் கூடுதலாகச் செலுத்துவது';

  @override
  String get hireFuel => 'எரிபொருள்';

  @override
  String get hireTolls => 'சுங்கக் கட்டணம்';

  @override
  String get hireParking => 'வாகன நிறுத்தக் கட்டணம்';

  @override
  String hireWaitingHours(String count) {
    return 'காத்திருப்பு, மணிநேரம்: $count';
  }

  @override
  String hireExtraHour(String amount) {
    return 'கூடுதல் காத்திருப்பு மணிநேரத்திற்கு $amount';
  }

  @override
  String get hireStop => 'கேட்பதை நிறுத்து';

  @override
  String get hireMine => 'உங்கள் விலைக் கோரிக்கைகள்';

  @override
  String get hireOpen => 'விலைகளுக்காகக் காத்திருக்கிறது';

  @override
  String get hireEnded => 'முடிந்தது';

  @override
  String get hireSee => 'விலைகளைப் பார்';

  @override
  String get hireBeingPaid => 'இந்த விலையைச் செலுத்துகிறீர்கள்';

  @override
  String get errorVanGone =>
      'இந்த வேன் இனி கிடைக்காது. வேறொன்றைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorVanSmall => 'இந்த வேனில் போதுமான இருக்கைகள் இல்லை.';

  @override
  String get errorHireTime =>
      'இப்போதிலிருந்து குறைந்தது 3 மணிநேரத்திற்குப் பின் உள்ள நேரத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorHirePaying =>
      'ஏற்கனவே ஒரு விலையை ஏற்றுள்ளீர்கள். முதலில் அதைச் செலுத்தவும் அல்லது விட்டுவிடவும்.';

  @override
  String get errorHireMany =>
      'திறந்த கோரிக்கைகள் அதிகம் உள்ளன. முதலில் ஒன்றை நிறுத்தவும்.';

  @override
  String get errorHireEnded => 'இந்தக் கோரிக்கை ஏற்கனவே முடிந்துவிட்டது.';

  @override
  String get errorBags => '0 முதல் 100 வரை ஓர் எண்ணை உள்ளிடவும்.';

  @override
  String get extraTitle => 'கூடுதல் கட்டணம்';

  @override
  String get extraMany => 'கூடுதல் கட்டணங்கள்';

  @override
  String extraAsks(String company) {
    return '$company கேட்பது';
  }

  @override
  String get extraRule =>
      'நீங்கள் ஏற்காவிட்டால் எதுவும் சேர்க்கப்படாது. எப்படியும் பயணம் நடக்கும்.';

  @override
  String extraApprove(String amount) {
    return '$amount ஐ ஏற்கிறேன்';
  }

  @override
  String get extraReject => 'ஏற்கவில்லை';

  @override
  String get extraAgreed => 'ஒப்புக்கொண்ட விலை';

  @override
  String get extraThis => 'இந்தக் கூடுதல் தொகை';

  @override
  String get extraEarlier => 'முன்பு ஏற்ற கூடுதல் தொகை';

  @override
  String get extraTotal => 'புதிய மொத்தம்';

  @override
  String get extraLook => 'பார்த்துப் பதிலளி';

  @override
  String get extraWaiting => 'உங்கள் பதிலுக்காகக் காத்திருக்கிறது';

  @override
  String get extraApproved => 'ஏற்கப்பட்டது, இன்னும் செலுத்தவில்லை';

  @override
  String get extraRejected => 'ஏற்கப்படவில்லை';

  @override
  String get extraPaid => 'செலுத்தப்பட்டது';

  @override
  String get extraGone =>
      'இந்தக் கட்டணத்திற்கு ஏற்கனவே பதிலளிக்கப்பட்டது, செலுத்தப்பட்டது அல்லது திரும்பப் பெறப்பட்டது.';

  @override
  String get extraPayNotYet =>
      'இணையக் கட்டணம் இன்னும் கிடைக்கவில்லை. உங்கள் ஒப்புதல் சேமிக்கப்பட்டது.';

  @override
  String get extraRefund =>
      'நீங்கள் செலுத்தும்போது இந்தக் கட்டணம் திரும்பப் பெறப்பட்டது. பணம் உங்களுக்குத் திரும்ப வரும்.';

  @override
  String get extraWaitTime => 'காத்திருப்பு நேரம்';

  @override
  String get extraStop => 'கூடுதல் நிறுத்தம்';

  @override
  String get extraRoute => 'பாதை மாற்றம்';

  @override
  String get extraNight => 'இரவுக் கட்டணம்';

  @override
  String get extraToll => 'சுங்கக் கட்டணம்';

  @override
  String get extraParking => 'வாகன நிறுத்தக் கட்டணம்';

  @override
  String get extraOther => 'வேறு ஏதாவது';

  @override
  String get extraTakenBack => 'திரும்பப் பெறப்பட்டது';

  @override
  String get movedTitle => 'உங்கள் வேன் மாறியுள்ளது';

  @override
  String movedTo(String company) {
    return 'நீங்கள் $company வேனுக்கு மாற்றப்பட்டுள்ளீர்கள்';
  }

  @override
  String movedWhy(String company) {
    return '$company வேனில் சிலரே பதிவு செய்தனர். அதே வழியில், அதே நாளில் வேறு வேனில் இப்போது உங்களுக்கு இருக்கை உள்ளது.';
  }

  @override
  String get movedCanSay => 'நீங்கள் மறுக்கலாம்.';

  @override
  String get movedChanges => 'என்ன மாறுகிறது';

  @override
  String get movedCompany => 'நிறுவனம்';

  @override
  String get movedLeaves => 'புறப்படும் நேரம்';

  @override
  String get movedSeats => 'இருக்கைகள்';

  @override
  String get movedPaid => 'நீங்கள் செலுத்தியது';

  @override
  String get movedMore => 'கூடுதலாகச் செலுத்த வேண்டியது';

  @override
  String movedProtected(String company) {
    return '$company எவ்வளவு கேட்டாலும், உங்கள் உறுதி செய்யப்பட்ட விலை மாறாது.';
  }

  @override
  String movedAnswerBy(String time) {
    return '$time க்குள் பதிலளிக்கவும்.';
  }

  @override
  String movedSilent(String company) {
    return 'நீங்கள் பதிலளிக்காவிட்டால், $company வேனில் பயணிப்பீர்கள்.';
  }

  @override
  String get movedSilentRefund =>
      'நீங்கள் பதிலளிக்காவிட்டால், உங்கள் பணம் திருப்பித் தரப்படும்.';

  @override
  String get movedOk => 'சரி, புதிய டிக்கெட்டைக் காட்டு';

  @override
  String get movedOther => 'வேறு பயணத்தைத் தேர்ந்தெடுக்கவும்';

  @override
  String get movedNo => 'வேண்டாம், பணத்தைத் திருப்பித் தரவும்';

  @override
  String get movedOtherHelp =>
      'இந்த வேன்கள் அதே வழியில், அதே நாளில் செல்கின்றன. இருக்கை விலை எதுவாக இருந்தாலும் நீங்கள் கூடுதலாக எதுவும் செலுத்த வேண்டாம்.';

  @override
  String get movedNone =>
      'வேறு எந்த வேனிலும் உங்களுக்குப் போதுமான காலி இருக்கைகள் இல்லை.';

  @override
  String get movedTake => 'இந்தப் பயணத்தை எடுக்கிறேன்';

  @override
  String get movedNoTrip =>
      'எந்தப் பயணமும் பொருந்தவில்லை, பணத்தைத் திருப்பித் தரவும்';

  @override
  String movedFree(String count) {
    return 'காலி இருக்கைகள்: $count';
  }

  @override
  String get movedSure =>
      'இந்தப் பயணத்தை ரத்து செய்து பணத்தைத் திரும்பப் பெறவா?';

  @override
  String get movedFee => 'ரத்துக் கட்டணம்';

  @override
  String get movedBack => 'உங்களுக்குத் திரும்பக் கிடைப்பது';

  @override
  String get movedNoFee => 'மாற்றம் உங்களால் ஏற்படாததால் கட்டணம் இல்லை.';

  @override
  String get movedSeatGone => 'உங்கள் இருக்கை வேறு ஒருவருக்கு வழங்கப்படும்.';

  @override
  String movedRefund(String amount) {
    return '$amount திருப்பித் தரவும்';
  }

  @override
  String get movedGoBack => 'பின்செல்';

  @override
  String get movedRefused => 'நீங்கள் மாற்றத்தை மறுத்தீர்கள்';

  @override
  String get movedRefusedHelp =>
      'பயணம் ரத்து செய்யப்பட்டது. உங்கள் பணம் அனுப்பப்பட்டதும் தெரிவிப்போம்.';

  @override
  String get movedLook => 'மாற்றத்தைப் பார்த்து பதிலளிக்கவும்';

  @override
  String get movedNewTrip => 'உங்கள் புதிய பயணம் பதிவு செய்யப்பட்டது';

  @override
  String get errorMoveGone =>
      'இந்தப் பயணத்தை இனி தேர்ந்தெடுக்க முடியாது. மீண்டும் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorMoveAnswered =>
      'பதிலளிக்கும் நேரம் முடிந்துவிட்டது, அல்லது நீங்கள் ஏற்கனவே பதிலளித்துவிட்டீர்கள்.';

  @override
  String get cancelTitle => 'இந்த முன்பதிவை ரத்து செய்யவா?';

  @override
  String get cancelLink => 'இந்த முன்பதிவை ரத்து செய்';

  @override
  String get cancelBackTo => 'நீங்கள் செலுத்திய வழியிலேயே பணம் திரும்ப வரும்.';

  @override
  String get cancelGone =>
      'உங்கள் டிக்கெட் இனி செல்லாது. உங்கள் இடத்தை மற்றவர்கள் முன்பதிவு செய்யலாம்.';

  @override
  String cancelDo(String amount) {
    return 'ரத்து செய்து $amount திரும்பப் பெறு';
  }

  @override
  String get cancelDoNone => 'பணம் திரும்பாமல் ரத்து செய்';

  @override
  String get cancelKeep => 'முன்பதிவை வைத்துக்கொள்';

  @override
  String get refundTitle => 'பணம் திரும்பப் பெறுதல்';

  @override
  String get refundOnWay => 'உங்களுக்கு வந்துகொண்டிருக்கிறது';

  @override
  String get refundBack => 'உங்களுக்குத் திருப்பிச் செலுத்தப்பட்டது';

  @override
  String get refundCheck => 'இந்தத் தொகையைச் சரிபார்க்கிறோம்';

  @override
  String get refundRefused => 'இந்தத் தொகை அங்கீகரிக்கப்படவில்லை';

  @override
  String get refundCancelled => 'நீங்கள் முன்பதிவை ரத்து செய்தீர்கள்';

  @override
  String get refundCompany => 'நிறுவனம் பயணத்தை ரத்து செய்தது';

  @override
  String get refundTwice => 'நீங்கள் இரண்டு முறை செலுத்தினீர்கள்';

  @override
  String get refundLate => 'உங்கள் கட்டணம் தாமதமாக வந்தது';

  @override
  String get refundAmount => 'தொகை சரியாக இல்லை';

  @override
  String get refundApproved => 'தொகை அங்கீகரிக்கப்பட்டது';

  @override
  String get refundSent => 'உங்கள் வங்கிக்கு அனுப்பப்பட்டது';

  @override
  String get refundReceived => 'பணம் கிடைத்தது';

  @override
  String get refundNotYet => 'இன்னும் இல்லை';

  @override
  String get refundDepends => 'உங்கள் வங்கியைப் பொறுத்தது';

  @override
  String get refundExtra => 'கூடுதல் கட்டணத்திற்கு';

  @override
  String get refundTest =>
      'சோதனை மட்டும். கட்டண நிறுவனம் இன்னும் இணைக்கப்படாததால் உண்மையான பணம் நகராது.';

  @override
  String get refundNone =>
      'இந்த முன்பதிவுக்குத் திரும்ப வர வேண்டிய பணம் இல்லை.';

  @override
  String get mineDetails => 'விவரங்கள்';

  @override
  String get errorCancelChanged =>
      'திரும்பும் தொகை மாறிவிட்டது. புதிய தொகையைப் பாருங்கள்.';

  @override
  String get errorCancelMove =>
      'உங்கள் வேன் மாறிவிட்டது. முதலில் அதற்குப் பதிலளிக்கவும்.';

  @override
  String get errorCancelLate => 'இந்த முன்பதிவை இனி ரத்து செய்ய முடியாது.';

  @override
  String get goTrips => 'உங்கள் பயணங்கள்';

  @override
  String get goTripsNone => 'இப்போது உங்களுக்குப் பயணங்கள் இல்லை.';

  @override
  String get goTripsPast => 'முடிந்த பயணங்கள்';

  @override
  String goSold(String sold, String count) {
    return '$count இருக்கைகளில் $sold விற்பனையானது';
  }

  @override
  String get goNew => 'உங்களுக்குப் புதிய பயணம்';

  @override
  String get goAccept => 'ஏற்கிறேன்';

  @override
  String get goAccepted => 'ஏற்கப்பட்டது';

  @override
  String get goCannot =>
      'இந்தப் பயணத்தை ஓட்ட முடியாவிட்டால், உங்கள் நிறுவனத்தை அழைக்கவும்.';

  @override
  String get goStart => 'இந்தப் பயணத்தைத் தொடங்கு';

  @override
  String goStartFrom(String time) {
    return '$time முதல் தொடங்கலாம்.';
  }

  @override
  String get goFinish => 'இந்தப் பயணத்தை முடி';

  @override
  String get goFinishSure => 'எல்லாப் பயணிகளும் இறங்கிவிட்டார்களா?';

  @override
  String get goFinishYes => 'ஆம், பயணத்தை முடி';

  @override
  String get goNotYet => 'இன்னும் இல்லை';

  @override
  String get goOnRoad => 'பயணத்தில்';

  @override
  String get goDone => 'பயணம் முடிந்தது';

  @override
  String get goDoneHelp =>
      'புறப்படும் முன் வேனில் பைகள் உள்ளனவா எனப் பாருங்கள்.';

  @override
  String goPassengersCount(String count) {
    return 'பயணிகள்: $count';
  }

  @override
  String goGetOn(String count) {
    return '$count பேர் ஏறுகிறார்கள்';
  }

  @override
  String goGetOff(String count) {
    return '$count பேர் இறங்குகிறார்கள்';
  }

  @override
  String get goNobody => 'இன்னும் யாரும் முன்பதிவு செய்யவில்லை.';

  @override
  String get errorGoEarly =>
      'புறப்படுவதற்கு ஒரு மணி நேரத்திற்கு முன்பிருந்து பயணத்தைத் தொடங்கலாம்.';

  @override
  String get errorGoFinishEarly =>
      'புறப்படும் நேரத்திற்கு முன் பயணத்தை முடிக்க முடியாது.';

  @override
  String get errorGoNobody =>
      'இந்தப் பயணத்தை யாரும் முன்பதிவு செய்யவில்லை, எனவே தொடங்க முடியாது.';

  @override
  String get errorGoBlocked =>
      'வேன் அல்லது ஓட்டுநர் இன்னும் வேறு பயணத்தில் உள்ளார், அல்லது இனி ஓட்ட அனுமதி இல்லை.';

  @override
  String get errorGoChanged => 'இந்தப் பயணம் மாறிவிட்டது. மீண்டும் பாருங்கள்.';

  @override
  String get earnTitle => 'வருமானமும் கொடுப்பனவுகளும்';

  @override
  String earnNext(String day) {
    return 'அடுத்த கொடுப்பனவு, $day';
  }

  @override
  String earnTo(String bank, String digits) {
    return '$bank, முடிவு $digits';
  }

  @override
  String get earnNoBank =>
      'உங்கள் வங்கிக் கணக்கு அங்கீகரிக்கப்பட்ட பின்னரே பணம் அனுப்ப முடியும்.';

  @override
  String get earnWaiting => 'இன்னும் அனுப்பப்படாதவை';

  @override
  String get earnWaitingHelp =>
      'பயணம் முடிந்து, கட்டண நிறுவனம் எங்களுக்குப் பணம் அனுப்பியதும் அது கொடுப்பனவில் சேரும். இதற்கு 2 நாட்கள் ஆகலாம்.';

  @override
  String get earnNoneWaiting => 'காத்திருக்கும் வருமானம் இல்லை.';

  @override
  String get earnEarlier => 'கொடுப்பனவுகள்';

  @override
  String get earnNone => 'இதுவரை கொடுப்பனவுகள் இல்லை.';

  @override
  String get earnTrip => 'பயணம்';

  @override
  String get earnVan => 'வேன்';

  @override
  String get earnPaid => 'பயணிகள் செலுத்தியது';

  @override
  String get earnCommission => 'தரகுக் கட்டணம்';

  @override
  String get earnMoved => 'மாற்றப்பட்ட பயணிகள்';

  @override
  String get earnBefore => 'முன்பிருந்து கொண்டுவரப்பட்டது';

  @override
  String get earnYouGet => 'உங்களுக்கு';

  @override
  String get earnExpected => 'எதிர்பார்க்கும் நாள்';

  @override
  String get earnDay => 'கொடுப்பனவு நாள்';

  @override
  String get earnAmount => 'தொகை';

  @override
  String get earnReference => 'குறிப்பு எண்';

  @override
  String get earnState => 'நிலை';

  @override
  String get earnStatement => 'உங்கள் கணக்கு அறிக்கை';

  @override
  String get earnOpen => 'அறிக்கை';

  @override
  String earnOf(String day) {
    return '$day கொடுப்பனவு';
  }

  @override
  String get earnTrips => 'இந்தக் கொடுப்பனவில் உள்ள பயணங்கள்';

  @override
  String get earnTripOpen => 'பயணம் முடியவில்லை';

  @override
  String get earnOnWay => 'அட்டைப் பணம் வந்துகொண்டிருக்கிறது';

  @override
  String get earnReady => 'தயார்';

  @override
  String get payToApprove => 'அங்கீகாரத்திற்குக் காத்திருக்கிறது';

  @override
  String get payNoAccount => 'வங்கிக் கணக்கிற்குக் காத்திருக்கிறது';

  @override
  String get paySent => 'வங்கிக்கு அனுப்பப்பட்டது';

  @override
  String get payDone => 'உங்கள் வங்கியில்';

  @override
  String get payReturned => 'வங்கி திருப்பி அனுப்பியது';

  @override
  String get payOnHold => 'நிறுத்தி வைக்கப்பட்டுள்ளது';

  @override
  String payHeldNote(String day) {
    return 'உங்கள் பணப்பரிமாற்றங்கள் $day முதல் நிறுத்தி வைக்கப்பட்டுள்ளன. முதலில் ஒன்றைச் சரிபார்க்கிறோம், பின்னர் உங்களைத் தொடர்புகொள்வோம். உங்கள் வருமானம் பாதுகாப்பாக உள்ளது.';
  }

  @override
  String get payNextTime => 'அடுத்த கொடுப்பனவிற்குச் செல்கிறது';

  @override
  String get payNothing => 'செலுத்த எதுவும் இல்லை';

  @override
  String get errorPayoutNone => 'இந்தக் கொடுப்பனவு இல்லை.';

  @override
  String get earnLeaves => 'புறப்பாடு';

  @override
  String get cashHow => 'எப்படிச் செலுத்த விரும்புகிறீர்கள்?';

  @override
  String get cashOnline => 'இப்போதே ஆன்லைனில் செலுத்து';

  @override
  String get cashDriver => 'ஓட்டுநரிடம் பணமாக';

  @override
  String cashWhen(String amount) {
    return 'ஏறும்போது $amount செலுத்தவும்';
  }

  @override
  String get cashSame => 'அட்டைக்கும் பணத்திற்கும் ஒரே விலை.';

  @override
  String get cashBook => 'என் இருக்கைகளை முன்பதிவு செய்';

  @override
  String get cashBookVan => 'இந்த வேனை முன்பதிவு செய்';

  @override
  String get cashTick => 'முன்பதிவு செய்ய மேலுள்ள பெட்டியில் குறியிடவும்';

  @override
  String cashBring(String amount) {
    return '$amount பணமாகக் கொண்டு வாருங்கள்';
  }

  @override
  String get cashPaid => 'ஓட்டுநரிடம் செலுத்தியது';

  @override
  String get cashLeft => 'இன்னும் செலுத்த வேண்டியது';

  @override
  String cashReceipt(String reference) {
    return 'ரசீது $reference';
  }

  @override
  String get cashFare => 'கட்டணம்';

  @override
  String get cashNothing =>
      'நீங்கள் எதுவும் செலுத்த வேண்டியதில்லை. ஓட்டுநரிடம் இன்னும் செலுத்தவில்லை.';

  @override
  String get cashCancel => 'முன்பதிவை ரத்து செய்';

  @override
  String get cashSure => 'இந்தப் பயணத்தை ரத்து செய்யவா?';

  @override
  String get cashRefuse => 'வேண்டாம், என் பயணத்தை ரத்து செய்';

  @override
  String get cashNoTrip => 'எந்தப் பயணமும் பொருந்தவில்லை, முன்பதிவை ரத்து செய்';

  @override
  String get cashSilent =>
      'நீங்கள் பதிலளிக்காவிட்டால், உங்கள் முன்பதிவு ரத்து செய்யப்படும்.';

  @override
  String get errorCashOff =>
      'இந்தப் பயணத்திற்கு இனி பணமாகச் செலுத்த முடியாது. ஆன்லைனில் செலுத்தவும்.';

  @override
  String get errorCashMany =>
      'உங்களிடம் ஏற்கனவே பணமாகச் செலுத்தும் 3 முன்பதிவுகள் உள்ளன. இதற்கு ஆன்லைனில் செலுத்தவும்.';

  @override
  String get cashTitle => 'பயணிகளிடமிருந்து பணம்';

  @override
  String get cashFrom => 'பயணியிடமிருந்து பணம்';

  @override
  String get cashDue => 'பெற வேண்டியது';

  @override
  String get cashField => 'நீங்கள் பெற்ற தொகை, LKR';

  @override
  String get cashNow => 'இப்போது பெற்றது';

  @override
  String get cashDone => 'பெற்றது';

  @override
  String get cashOpen => 'இன்னும் பெற வேண்டியது';

  @override
  String get cashHelp =>
      'பயணிக்கு SMS மூலம் ரசீது கிடைக்கும். இந்தப் பணம் உங்களிடம் இருப்பதை நிறுவனம் பார்க்கும். இதற்கான தரகுக் கட்டணம் நிறுவனத்தின் அடுத்த கொடுப்பனவிலிருந்து எடுக்கப்படும்.';

  @override
  String cashGot(String amount) {
    return '$amount பெற்றுக்கொண்டேன்';
  }

  @override
  String get cashLater => 'பயணம் தொடங்கிய பின் பணத்தைப் பதிவு செய்யலாம்.';

  @override
  String get errorCashMuch =>
      'இந்தப் பயணி இன்னும் செலுத்த வேண்டியதை விட இது அதிகம்.';

  @override
  String get earnCash => 'ஏற்கனவே உங்களிடம் உள்ள பணம்';

  @override
  String get earnCashOpen => 'பணம் இன்னும் பதிவு செய்யப்படவில்லை';

  @override
  String get boardAboard => 'ஏறிவிட்டார்';

  @override
  String get boardWaiting => 'காத்திருக்கிறது';

  @override
  String get boardMissed => 'வரவில்லை';

  @override
  String boardCount(String count, String total) {
    return '$total பேரில் $count பேர் ஏறிவிட்டனர்';
  }

  @override
  String get boardScan => 'டிக்கெட்டை ஸ்கேன் செய்';

  @override
  String get boardHold => 'பயணியின் குறியீட்டைச் சட்டகத்திற்குள் வைக்கவும்';

  @override
  String get boardType => 'டிக்கெட் எண்ணைத் தட்டச்சு செய்யவும்';

  @override
  String get boardNumber => 'டிக்கெட் எண்';

  @override
  String get boardCheck => 'டிக்கெட்டைச் சரிபார்';

  @override
  String get boardCamera =>
      'கேமராவைப் பயன்படுத்த முடியவில்லை. தொலைபேசி அமைப்புகளில் அனுமதிக்கவும் அல்லது எண்ணைத் தட்டச்சு செய்யவும்.';

  @override
  String get boardLater => 'பயணம் தொடங்கியதும் டிக்கெட்டுகளைச் சரிபார்க்கலாம்.';

  @override
  String boardOff(String place) {
    return '$place இல் இறங்குவார்.';
  }

  @override
  String get boardPaid => 'கட்டணம் ஆன்லைனில் செலுத்தப்பட்டது.';

  @override
  String get boardCash => 'உங்களுக்குப் பணமாகச் செலுத்துவார்.';

  @override
  String get boardNext => 'அடுத்த டிக்கெட்டை ஸ்கேன் செய்';

  @override
  String get boardBack => 'பட்டியலுக்குத் திரும்பு';

  @override
  String get boardNo => 'ஏற்ற வேண்டாம்';

  @override
  String boardUsed(String time) {
    return 'இந்த டிக்கெட் ஏற்கனவே $time மணிக்குப் பயன்படுத்தப்பட்டது. பயணியின் சொந்த டிக்கெட்டைத் திறக்கச் சொல்லவும்.';
  }

  @override
  String get boardOther => 'இந்த டிக்கெட் வேறொரு பயணத்திற்கானது.';

  @override
  String get boardEnded =>
      'இந்த டிக்கெட் இனி செல்லாது. செயலியில் டிக்கெட்டை மீண்டும் திறக்கச் சொல்லவும்.';

  @override
  String get boardUnknown => 'இது எங்கள் டிக்கெட் அல்ல.';

  @override
  String get boardAgain => 'மீண்டும் ஸ்கேன் செய்';

  @override
  String get boardSomeone => 'ஒரு பயணி வரவில்லை';

  @override
  String get boardWho => 'யார் வரவில்லை?';

  @override
  String get boardMissedHelp =>
      'பயணிக்குச் செய்தி அனுப்பப்படும். செலுத்தியவருக்குப் பணம் திரும்பக் கிடைக்காது. பணமாகச் செலுத்த இருந்தவர் எதுவும் செலுத்த மாட்டார், நிறுவனத்திற்கும் வருமானம் இல்லை.';

  @override
  String get boardNoneLeft => 'அனைவரும் ஏறிவிட்டனர்.';

  @override
  String get errorOnBoard => 'இந்த முன்பதிவில் ஒருவர் ஏற்கனவே ஏறிவிட்டார்.';

  @override
  String get errorCashTaken => 'இந்தப் பயணியிடம் ஏற்கனவே பணம் பெறப்பட்டுள்ளது.';

  @override
  String get trackShow => 'வேனைப் பின்தொடரவும்';

  @override
  String get trackTitle => 'உங்கள் வேன் வருகிறது';

  @override
  String get trackWaiting =>
      'பயணம் இன்னும் தொடங்கவில்லை. ஓட்டுநர் தொடங்கியதும் வேன் இங்கே தெரியும்.';

  @override
  String get trackNoPlace =>
      'பயணம் தொடங்கிவிட்டது. வேனின் இருப்பிடத்திற்காகக் காத்திருக்கிறோம்.';

  @override
  String get trackEnded => 'இந்தப் பயணம் முடிந்துவிட்டது.';

  @override
  String trackSeconds(String seconds) {
    return '$seconds வினாடிகளுக்கு முன் புதுப்பிக்கப்பட்டது';
  }

  @override
  String trackMinutes(String minutes) {
    return '$minutes நிமிடங்களுக்கு முன் புதுப்பிக்கப்பட்டது';
  }

  @override
  String trackArrives(String place) {
    return '$place வந்து சேரும் நேரம்';
  }

  @override
  String trackLate(String minutes) {
    return '$minutes நிமிடம் தாமதம்';
  }

  @override
  String get trackOnTime => 'சரியான நேரத்தில்';

  @override
  String get trackEstimate =>
      'கால அட்டவணையும் வேன் இருக்கும் இடமும் கொண்டு கணித்த நேரம். கோடு சரியான சாலை அல்ல.';

  @override
  String trackMap(String from, String to) {
    return '$from முதல் $to வரையான வழியின் வரைபடம்';
  }

  @override
  String get shareFamily => 'என் பயணத்தைக் குடும்பத்துடன் பகிர்';

  @override
  String get shareTripHelp =>
      'இணைப்பு உள்ளவர்கள் பயணம் முடியும் வரை வேனையும் வழியையும் பார்ப்பார்கள். உங்கள் பெயர், தொலைபேசி, கட்டணம் தெரியாது.';

  @override
  String get shareTripStart => 'இணைப்பை உருவாக்கு';

  @override
  String get shareTripSend => 'இணைப்பை அனுப்பு';

  @override
  String get shareTripCopy => 'இணைப்பை நகலெடு';

  @override
  String get shareTripCopied => 'நகலெடுக்கப்பட்டது';

  @override
  String get shareTripStop => 'பகிர்வதை நிறுத்து';

  @override
  String get followGone => 'இந்த இணைப்பு இனி வேலை செய்யாது.';

  @override
  String get followTitle => 'உங்களுடன் பகிரப்பட்ட பயணம்';

  @override
  String get gpsTitle => 'இந்தப் பயணத்தின்போது உங்கள் இருப்பிடத்தைப் பகிரவும்';

  @override
  String get gpsWhy => 'வேன் எங்கே என்று உங்கள் பயணிகள் பார்ப்பார்கள்.';

  @override
  String get gpsStarts => 'நீங்கள் பயணத்தைத் தொடங்கும்போது தொடங்கும்';

  @override
  String get gpsStops => 'நீங்கள் பயணத்தை முடிக்கும்போது நிற்கும்';

  @override
  String get gpsNever => 'பயணங்களுக்கு இடையில் ஒருபோதும் இயங்காது';

  @override
  String get gpsAllow => 'அனுமதித்து பயணத்தைத் தொடங்கு';

  @override
  String get gpsWithout => 'இருப்பிடம் இல்லாமல் தொடங்கு';

  @override
  String get gpsOn => 'உங்கள் இருப்பிடம் பகிரப்படுகிறது';

  @override
  String get gpsOff => 'உங்கள் பயணிகளால் வேனைப் பார்க்க முடியாது.';

  @override
  String get gpsTurnOn => 'இருப்பிடத்தை இயக்கு';

  @override
  String get goDirections => 'வரைபடத்தில் வழியைத் திற';

  @override
  String get alertsTitle => 'அறிவிப்புகள்';

  @override
  String alertsNew(String count) {
    return '$count புதியவை';
  }

  @override
  String get alertsNone =>
      'இன்னும் அறிவிப்புகள் இல்லை. உங்கள் பயணங்கள் பற்றிய செய்திகள் இங்கே தெரியும்.';

  @override
  String get alertsUnread => 'புதியது';

  @override
  String get alertsNow => 'இப்போது';

  @override
  String alertsMinutes(String count) {
    return '$count நிமி';
  }

  @override
  String alertsHours(String count) {
    return '$count மணி';
  }

  @override
  String get alertsShort => 'அறிவிப்பு';

  @override
  String get helpTitle => 'உதவி';

  @override
  String get helpEmergency => 'அவசரநிலை';

  @override
  String get helpEmergencyHelp =>
      'காவல்துறை அல்லது ஆம்புலன்ஸை அழைத்து, எங்கள் குழுவுக்கும் தெரிவிக்கவும்';

  @override
  String get helpPolice => 'காவல்துறையை அழைக்கவும், 119';

  @override
  String get helpAmbulance => 'ஆம்புலன்ஸை அழைக்கவும், 1990';

  @override
  String get helpAlertOnly => 'அழைக்காமல் எங்கள் குழுவுக்குத் தெரிவிக்கவும்';

  @override
  String get helpCallFirst =>
      'ஆபத்தில் இருந்தால் முதலில் அழைக்கவும். எங்கள் குழு காவல்துறைக்கோ ஆம்புலன்ஸுக்கோ மாற்றாகாது.';

  @override
  String get helpAlerted => 'எங்கள் குழுவுக்கு உங்கள் எச்சரிக்கை கிடைத்தது.';

  @override
  String get helpAlertFailed =>
      'எங்கள் குழுவுக்கு உங்கள் எச்சரிக்கை கிடைக்கவில்லை. தயவுசெய்து அழைக்கவும்.';

  @override
  String get helpAbout => 'எதைப் பற்றியது?';

  @override
  String get helpWrite => 'எங்களுக்கு எழுதுங்கள்';

  @override
  String get helpYours => 'உங்கள் செய்திகள்';

  @override
  String get helpWhichTrip => 'எந்தப் பயணம்?';

  @override
  String get helpNoTrip => 'என் பயணங்களில் எதுவுமில்லை';

  @override
  String get helpText => 'என்ன நடந்தது?';

  @override
  String get helpSend => 'அனுப்பு';

  @override
  String get helpAnswer => 'மீண்டும் எழுதுங்கள்';

  @override
  String get helpTeam => 'எங்கள் குழு';

  @override
  String get helpYou => 'நீங்கள்';

  @override
  String get helpWaiting => 'பதிலளிப்போம்';

  @override
  String get helpAnswered => 'பதிலளிக்கப்பட்டது';

  @override
  String get helpClosed => 'முடிந்தது';

  @override
  String get helpClosedHelp =>
      'இந்த உரையாடல் முடிந்தது. மேலும் உதவி தேவைப்பட்டால் புதிய செய்தி எழுதுங்கள்.';

  @override
  String get helpProblem => 'ஒரு சிக்கலைத் தெரிவிக்கவும்';

  @override
  String get helpProblemHelp =>
      'உங்கள் நிறுவனத்துக்கும் எங்கள் குழுவுக்கும் உடனே தெரிவிக்கப்படும்.';

  @override
  String get helpMore => 'முடிந்தால் ஏதாவது சேர்க்கவும்';

  @override
  String get helpGet => 'உதவி பெறு';

  @override
  String get topicEmergency => 'அவசரநிலை';

  @override
  String get topicBooking => 'என் முன்பதிவு';

  @override
  String get topicPayment => 'பணம் செலுத்துதல் அல்லது பணம் திரும்பப் பெறுதல்';

  @override
  String get topicDriver => 'ஓட்டுநர் அல்லது வாகனம்';

  @override
  String get topicLost => 'வேனில் விட்ட பொருள்';

  @override
  String get topicOther => 'வேறு ஏதாவது';

  @override
  String get topicBreakdown => 'வேன் பழுதடைந்தது';

  @override
  String get topicLate => 'நாங்கள் தாமதமாவோம்';

  @override
  String get topicMissed => 'பயணி வரவில்லை';

  @override
  String get topicRoad => 'சாலை மூடப்பட்டுள்ளது';

  @override
  String get topicCannotDrive => 'இந்தப் பயணத்தை என்னால் ஓட்ட முடியாது';

  @override
  String get errorTooManyOpen =>
      'உங்கள் மற்ற செய்திகளுக்கு நாங்கள் பதிலளிக்கும் வரை காத்திருக்கவும்.';

  @override
  String get refundComplaint =>
      'உங்கள் முறைப்பாட்டின் பின் முடிவு செய்யப்பட்டது';

  @override
  String get refundTeam => 'எங்கள் குழு முன்பதிவை ரத்து செய்தது';

  @override
  String earnComplaints(String amount) {
    return 'முறைப்பாட்டின் பின் $amount திரும்பச் சென்றது';
  }

  @override
  String get vanRateTitle => 'உங்கள் பயணம் எப்படி இருந்தது?';

  @override
  String get vanRateStars => 'நட்சத்திரங்கள்';

  @override
  String get vanRateStar1 => 'மிக மோசம்';

  @override
  String get vanRateStar2 => 'மோசம்';

  @override
  String get vanRateStar3 => 'பரவாயில்லை';

  @override
  String get vanRateStar4 => 'நன்று';

  @override
  String get vanRateStar5 => 'மிக நன்று';

  @override
  String get vanRateGood => 'எது நன்றாக இருந்தது?';

  @override
  String get vanRateOnTime => 'சரியான நேரம்';

  @override
  String get vanRateCleanVan => 'சுத்தமான வேன்';

  @override
  String get vanRateSafeDriving => 'பாதுகாப்பான ஓட்டம்';

  @override
  String get vanRateHelpfulDriver => 'உதவும் ஓட்டுநர்';

  @override
  String get vanRateMore => 'மற்றவர்களுக்கு மேலும் சொல்லுங்கள் (விருப்பம்)';

  @override
  String get vanRatePublic =>
      'இதை உங்கள் முதல் பெயருடன் அனைவரும் படிக்கலாம். பின்னர் மாற்ற முடியாது.';

  @override
  String get vanRateSend => 'மதிப்பீட்டை அனுப்பு';

  @override
  String get vanRateThis => 'இந்தப் பயணத்தை மதிப்பிடு';

  @override
  String get vanRateThanks => 'உங்கள் மதிப்பீட்டுக்கு நன்றி.';

  @override
  String get vanRateOver => 'இந்தப் பயணத்தை இனி மதிப்பிட முடியாது.';

  @override
  String get vanRateNotYet => 'பயணம் முடிந்ததும் மதிப்பிடலாம்.';

  @override
  String vanRateOf5(String stars) {
    return '5 இல் $stars நட்சத்திரங்கள்';
  }

  @override
  String vanRateNew(String company) {
    return '$company, புதிய உரிமையாளர்';
  }

  @override
  String vanRateTrips(String average, String count) {
    return 'மதிப்பீடு $average, $count பயணங்களிலிருந்து';
  }

  @override
  String vanRateTrip(String average) {
    return 'மதிப்பீடு $average, 1 பயணத்திலிருந்து';
  }

  @override
  String get vanRateSay => 'பயணிகள் சொல்வது';

  @override
  String get vanRateNone => 'இந்த நிறுவனத்தை இன்னும் யாரும் மதிப்பிடவில்லை.';

  @override
  String get vanRateSomebody => 'ஒரு பயணி';

  @override
  String companyStep(String step) {
    return 'படி $step / 3';
  }

  @override
  String get companyNextVan => 'அடுத்து: உங்கள் வேன்';

  @override
  String get companyNextBank => 'அடுத்து: உங்கள் வங்கிக் கணக்கு';

  @override
  String get companySee => 'எனது பதிவைப் பார்';

  @override
  String get companyReady =>
      'உங்கள் ஆவணங்களும் வேனும் அங்கீகரிக்கப்பட்டதும் பயணங்களை விற்கலாம். வங்கிக் கணக்கு அங்கீகரிக்கப்பட்டதும் பணம் அனுப்பத் தொடங்குவோம்.';

  @override
  String companyMe(String name) {
    return '$name (நீங்கள்) இந்த வேனை ஓட்டுகிறார்';
  }

  @override
  String get companyIDriveThis => 'இந்த வேனை நான் ஓட்டுகிறேன்';

  @override
  String get companyOnWebsite =>
      'கூடுதல் ஓட்டுநர்கள், இருக்கை அமைப்பு, தினசரி சேவைகள் ஆகியவை நிறுவன இணையதளத்தில் உள்ளன.';

  @override
  String get companySell => 'பயணத்தை விற்கவும்';

  @override
  String get companyPutOnSale => 'விற்பனைக்கு வை';

  @override
  String get companyOnSale => 'பயணம் விற்பனைக்கு வந்துள்ளது.';

  @override
  String get companySeatPays => 'ஒரு இருக்கைக்குப் பயணி செலுத்துவது';

  @override
  String get companySeatGet => 'ஒரு இருக்கைக்கு உங்களுக்குக் கிடைப்பது';

  @override
  String get companyVanGet => 'முழு வேனுக்கு உங்களுக்குக் கிடைப்பது';

  @override
  String get companyNewHire => 'புதிய முழு வேன் கோரிக்கை';

  @override
  String companyFew(String sold, String count) {
    return '$count இருக்கைகளில் $sold மட்டுமே விற்கப்பட்டுள்ளன';
  }

  @override
  String get companyRunOrMove => 'பயணத்தை இயக்கவும், அல்லது பயணிகளை மாற்றவும்';

  @override
  String get companyNoMinimum =>
      'இந்தப் பயணத்தை நீங்கள் இயக்கலாம். குறைந்தபட்ச எண்ணிக்கை இல்லை.';

  @override
  String get companyMoveSure =>
      'இந்தப் பயணிகளை இப்போது மாற்றவா? இதைத் திரும்பப் பெற முடியாது.';

  @override
  String get companyIfNeeded => 'உங்கள் வேனுக்குத் தேவைப்பட்டால்';

  @override
  String get genderTitle => 'பெண்ணா, ஆணா?';

  @override
  String get genderWoman => 'பெண்';

  @override
  String get genderMan => 'ஆண்';

  @override
  String get genderNone => 'சொல்ல விரும்பவில்லை';

  @override
  String get errorGender => 'ஒன்றைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get hireWomen => 'எத்தனை பேர் பெண்கள் (காலியாக விடலாம்)';

  @override
  String get hireMen => 'எத்தனை பேர் ஆண்கள் (காலியாக விடலாம்)';

  @override
  String get errorGroup =>
      'பெண்களும் ஆண்களும் சேர்ந்து பயணிகளின் எண்ணிக்கையை விட அதிகமாக இருக்க முடியாது.';

  @override
  String get privWomen => 'பெண்கள்';

  @override
  String get privMen => 'ஆண்கள்';

  @override
  String get privNotStated => 'குறிப்பிடவில்லை';

  @override
  String get privSeats => 'முன்பதிவான இருக்கைகள்';

  @override
  String get privBookings => 'முன்பதிவுகள்';

  @override
  String get privHidden => 'இன்னும் வெளியிடப்படவில்லை';

  @override
  String get privWaits =>
      'பெயர்கள், தொலைபேசி எண்கள், இடங்கள் எங்கள் குழு வெளியிடும் வரை மறைக்கப்பட்டிருக்கும்.';

  @override
  String privFrom(String time) {
    return 'பெயர்கள், தொலைபேசி எண்கள், இடங்களை $time முதல் பார்க்கலாம்.';
  }

  @override
  String get changeLink => 'மாற்று, நிறுத்தி வை அல்லது ரத்து செய்';

  @override
  String get changeTitle => 'இந்த முன்பதிவை மாற்று';

  @override
  String get changeMove => 'என் இருக்கைகளை மாற்று';

  @override
  String get changeMoveHelp =>
      'வேறு தேதி அல்லது காலி இருக்கைகள் உள்ள வேறு வேன்';

  @override
  String get changeHold => 'என் டிக்கெட்டை நிறுத்தி வை';

  @override
  String get changeHoldHelp =>
      'இப்போது டோக்கன் பெற்று, புதிய தேதியைப் பிறகு தேர்ந்தெடுங்கள்';

  @override
  String get changeCancel => 'ரத்து செய்து பணத்தைத் திரும்பப் பெறு';

  @override
  String changeCancelHelp(String percent) {
    return 'இப்போது $percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String changeMoveUntil(String time) {
    return '$time வரை இருக்கைகளை மாற்றலாம்.';
  }

  @override
  String changeHoldUntil(String time) {
    return '$time வரை டிக்கெட்டை நிறுத்தி வைக்கலாம்.';
  }

  @override
  String changeEnded(String time) {
    return '$time மணிக்கு முடிந்தது';
  }

  @override
  String get changeOff => 'தற்போது முடியாது';

  @override
  String get changeDate => 'புதிய தேதி';

  @override
  String get changeAnyDate => 'எல்லா தேதிகளையும் காட்டு';

  @override
  String changeVans(String count) {
    return '$count பேருக்கு இடம் உள்ள வேன்கள்';
  }

  @override
  String get changeNone =>
      'போதிய காலி இருக்கைகள் உள்ள வேன் இல்லை. வேறு தேதியை முயற்சிக்கவும்.';

  @override
  String changeNewPrice(String count) {
    return 'புதிய வேனில் இருக்கைகள்: $count';
  }

  @override
  String get changeTokenValue => 'உங்கள் டோக்கனின் மதிப்பு';

  @override
  String get changeGone =>
      'பழைய இருக்கைகள் மீண்டும் விற்பனைக்கு வரும், பழைய டிக்கெட்டுகள் செல்லாது.';

  @override
  String get changeSeats =>
      'இருக்கைகள் உங்களுக்காகத் தேர்ந்தெடுக்கப்படும். புதிய டிக்கெட்டில் பார்க்கலாம்.';

  @override
  String changeCap(String percent) {
    return 'புதிய முன்பதிவைப் பிறகு ரத்து செய்தால் அதிகபட்சம் $percent% திரும்பக் கிடைக்கும்.';
  }

  @override
  String get changeDo => 'என் இருக்கைகளை மாற்று';

  @override
  String changePay(String amount) {
    return '$amount செலுத்தி மாற்று';
  }

  @override
  String get changeUse => 'என் டோக்கனில் முன்பதிவு செய்';

  @override
  String changeUsePay(String amount) {
    return '$amount செலுத்தி முன்பதிவு செய்';
  }

  @override
  String get changeDone => 'உங்கள் இருக்கைகள் மாற்றப்பட்டன';

  @override
  String changeNew(String reference) {
    return 'உங்கள் இருக்கைகள் முன்பதிவு $reference க்கு மாறின.';
  }

  @override
  String get changeNewShow => 'புதிய முன்பதிவைக் காட்டு';

  @override
  String get changeCredit => 'ஏற்கனவே செலுத்தியது';

  @override
  String get changeKeepOld =>
      'நீங்கள் செலுத்தும் வரை பழைய இருக்கைகள் உங்களுடையவை.';

  @override
  String get holdWhat => 'என்ன நடக்கும்';

  @override
  String get holdStep1 => 'உங்களுக்கு டோக்கன் எண் கிடைக்கும்';

  @override
  String get holdStep1Help => 'உங்கள் இருக்கைகள் மீண்டும் விற்பனைக்கு வரும்';

  @override
  String get holdStep2 => 'புதிய தேதியைப் பிறகு தேர்ந்தெடுப்பீர்கள்';

  @override
  String get holdStep2Help => 'இந்த வழியில் காலி இருக்கைகள் உள்ள எந்த வேனும்';

  @override
  String get holdStep3 => 'டோக்கனை உள்ளிடுவீர்கள்';

  @override
  String get holdStep3Help => 'அது உங்கள் இருக்கைகளுக்குச் செலுத்தும்';

  @override
  String holdTerms(String months) {
    return 'டோக்கன் $months மாதங்கள் செல்லும். புதிய பயணம் அதிகமாக இருந்தால் மீதியைச் செலுத்துவீர்கள். குறைவாக இருந்தால் மீதியைத் திருப்பி அனுப்புவோம்.';
  }

  @override
  String get holdNumber => 'உங்கள் டோக்கன் எண்';

  @override
  String get holdCopy => 'எண்ணை நகலெடு';

  @override
  String get holdCopied => 'நகலெடுக்கப்பட்டது';

  @override
  String get holdStatus => 'நிலை';

  @override
  String get holdHeld => 'நிறுத்தி வைக்கப்பட்டுள்ளது';

  @override
  String get holdUsed => 'பயன்படுத்தப்பட்டது';

  @override
  String get holdRefunded => 'பணம் திரும்ப அளிக்கப்பட்டது';

  @override
  String get holdExpired => 'காலம் முடிந்தது';

  @override
  String get holdUntil => 'செல்லுபடியாகும் தேதி';

  @override
  String get holdRoute => 'வழி';

  @override
  String get holdSeats => 'இருக்கைகள்';

  @override
  String get holdValue => 'மதிப்பு';

  @override
  String get holdOnce =>
      'எண்ணை SMS மூலமும் அனுப்புகிறோம். ஒரு முறை மட்டும், உங்கள் கணக்கில் மட்டுமே செல்லும்.';

  @override
  String get holdChoose => 'புதிய தேதியைத் தேர்ந்தெடு';

  @override
  String get holdExpiredHelp =>
      'இப்போது என்ன செய்யலாம் என எங்கள் குழுவிடம் கேளுங்கள்.';

  @override
  String get holdMine => 'நிறுத்தி வைத்த டிக்கெட்டுகள்';

  @override
  String get holdUseLink => 'டிக்கெட் டோக்கனைப் பயன்படுத்து';

  @override
  String get holdUseTitle => 'என் டோக்கனைப் பயன்படுத்து';

  @override
  String get holdEnter => 'டோக்கன் எண்';

  @override
  String get holdFind => 'வேன்களைத் தேடு';

  @override
  String get holdShow => 'டோக்கனைக் காட்டு';

  @override
  String get refundDifference => 'புதிய பயணத்தின் விலை குறைவு';

  @override
  String get refundToken => 'நிறுத்தி வைத்த டிக்கெட்டின் பணம் அளிக்கப்பட்டது';

  @override
  String get errorChangeLate =>
      'இந்த டிக்கெட்டை மாற்றவோ நிறுத்தி வைக்கவோ நேரம் கடந்துவிட்டது.';

  @override
  String get errorChangeOff => 'தற்போது இது முடியாது.';

  @override
  String get errorChangePrice => 'விலை மாறியுள்ளது. மீண்டும் பாருங்கள்.';

  @override
  String get errorToken => 'இந்த டோக்கன் உங்கள் கணக்கில் இல்லை.';

  @override
  String get errorTokenUsed => 'இந்த டோக்கன் ஏற்கனவே பயன்படுத்தப்பட்டது.';

  @override
  String get errorTokenOver => 'இந்த டோக்கன் இனி செல்லாது.';

  @override
  String get mineMoved => 'மாற்றப்பட்டது';

  @override
  String get nicNumber => 'தேசிய அடையாள அட்டை (NIC) எண்';

  @override
  String get nicHelp =>
      'இதைத் தவிர்க்கலாம். வேறு தொலைபேசியிலிருந்து நீங்கள் அழைத்தால், இந்த எண்ணால் எங்கள் குழு உங்கள் முன்பதிவுகளைக் கண்டுபிடிக்கும். இதை மறையாக்கம் செய்து சேமிக்கிறோம், கடைசி எழுத்துகளை மட்டும் காட்டுகிறோம்.';

  @override
  String nicSaved(String ending) {
    return 'சேமிக்கப்பட்டது, முடிவு $ending';
  }

  @override
  String get nicSave => 'NIC எண்ணைச் சேமிக்க';

  @override
  String get nicRemove => 'NIC எண்ணை நீக்க';

  @override
  String get nicWrong => 'இது இலங்கை அடையாள அட்டை எண் அல்ல.';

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
  String get tripSchedules => 'பயண அட்டவணைகள்';

  @override
  String get tripTrips => 'பயணங்கள்';

  @override
  String get tripReturnTrips => 'திரும்பும் பயணங்கள்';

  @override
  String get tripNew => 'திரும்பும் பயணத்தை உருவாக்கு';

  @override
  String get tripWhere => 'எங்கே, எப்போது';

  @override
  String get tripFrom => 'எங்கிருந்து';

  @override
  String get tripTo => 'எங்கே';

  @override
  String get tripDate => 'தேதி';

  @override
  String get tripLeaves => 'புறப்படும் நேரம்';

  @override
  String get tripArrives => 'சேரும் நேரம்';

  @override
  String tripEstimate(String time, String distance) {
    return 'சுமார் $time அளவில் சேரும். சாலை வழியே $distance கி.மீ. சரியான நேரம் தெரிந்தால் எழுதவும்.';
  }

  @override
  String get tripEditStops => 'நிறுத்தங்களை மாற்று';

  @override
  String get tripPickup => 'ஏறும் இடம்';

  @override
  String get tripDropoff => 'இறங்கும் இடம்';

  @override
  String tripPickupAt(String place, String time) {
    return 'ஏறும் இடம்: $place, $time';
  }

  @override
  String tripDropoffAt(String place, String time) {
    return 'இறங்கும் இடம்: $place, $time';
  }

  @override
  String get tripStopKind => 'பயணிகள்';

  @override
  String get tripPlace => 'இடம்';

  @override
  String get tripTime => 'நேரம்';

  @override
  String get tripAddPickup => 'ஏறும் இடத்தைச் சேர்';

  @override
  String get tripAddDropoff => 'இறங்கும் இடத்தைச் சேர்';

  @override
  String get tripPlainStops => 'தொடக்கமும் முடிவும் மட்டும்';

  @override
  String get tripOwnStop =>
      'உங்கள் அலுவலகம் போன்ற சொந்த நிறுத்தத்தைச் சேர்க்கவும்';

  @override
  String get tripOwnStopName => 'நிறுத்தத்தின் பெயர்';

  @override
  String get tripOwnStopSave => 'நிறுத்தத்தைச் சேமி';

  @override
  String get tripOwnStopSaved =>
      'சேமிக்கப்பட்டது. இப்போது அதை இடமாகத் தேர்ந்தெடுக்கலாம்.';

  @override
  String get tripSell => 'எங்கே விற்க விரும்புகிறீர்கள்?';

  @override
  String get tripBoth => 'இரண்டு பிரிவுகளிலும்';

  @override
  String get tripBothHelp =>
      'முதலில் உறுதியாகும் முன்பதிவு தீர்மானிக்கும்: இருக்கைகளா, முழு வேனா';

  @override
  String get tripSeatsOnly => 'இருக்கை முன்பதிவு மட்டும்';

  @override
  String get tripSeatsOnlyHelp => 'பயணிகள் வேனைப் பகிர்வார்கள்';

  @override
  String get tripFullVan => 'முழு வேன்';

  @override
  String get tripFullVanOnly => 'முழு வேன் வாடகை மட்டும்';

  @override
  String get tripFullVanHelp => 'ஒரு குழு வேனை எடுக்கும்';

  @override
  String get tripSeatPrice => 'ஓர் இருக்கையின் விலை, LKR';

  @override
  String get tripVanPrice => 'முழு வேனின் விலை, LKR';

  @override
  String get tripTransfers =>
      'மற்ற நிறுவனங்களின் பயணிகளை இந்தப் பயணத்திற்கு மாற்றலாம்';

  @override
  String get tripNote => 'பயணிகளுக்கான குறிப்பு';

  @override
  String get tripWhichVan => 'எந்த வேன்?';

  @override
  String get tripTimesFirst =>
      'முதலில் இடங்கள், தேதி, நேரத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String tripVanSeats(String vehicle, String count) {
    return '$vehicle, $count இருக்கைகள்';
  }

  @override
  String tripDriverFree(String name) {
    return 'ஓட்டுநர்: $name, அந்த நேரத்தில் ஓய்வு';
  }

  @override
  String get tripVanNotApproved =>
      'இன்னும் அங்கீகரிக்கப்படவில்லை, அல்லது பயன்பாட்டில் இல்லை';

  @override
  String get tripVanPapers => 'பயணம் முடியும் முன் ஓர் ஆவணம் காலாவதியாகிறது';

  @override
  String get tripDriverNotApproved => 'இன்னும் அங்கீகரிக்கப்படவில்லை';

  @override
  String get tripDriverLicence => 'பயணம் முடியும் முன் உரிமம் காலாவதியாகிறது';

  @override
  String get tripBusy => 'அந்த நேரத்தில் வேறு பயணம் உள்ளது';

  @override
  String get tripPreview => 'பயணிகள் பார்ப்பது';

  @override
  String get tripSeats => 'இருக்கைகள்';

  @override
  String get tripSeat => 'இருக்கை';

  @override
  String get tripIfAll => 'எல்லா இருக்கைகளும் விற்றால்';

  @override
  String get tripIfVan => 'வேன் வாடகைக்குப் போனால்';

  @override
  String tripCommission(String percent) {
    return 'எங்கள் தரகு, $percent%';
  }

  @override
  String get tripYouGet => 'உங்களுக்குக் கிடைப்பது';

  @override
  String get tripPublish => 'பயணத்தை வெளியிடு';

  @override
  String get tripSave => 'பிறகு தொடரச் சேமி';

  @override
  String get tripSavedOnly =>
      'பயணம் வரைவாகச் சேமிக்கப்பட்டது, ஆனால் விற்பனையில் இல்லை.';

  @override
  String get tripComing => 'வரவுள்ளவை';

  @override
  String get tripOnRoad => 'பயணத்தில்';

  @override
  String get tripFinished => 'முடிந்தவை';

  @override
  String get tripCancelled => 'ரத்தானவை';

  @override
  String get tripPaused => 'இடைநிறுத்தம்';

  @override
  String get tripDraft => 'வரைவு';

  @override
  String get tripSoldOut => 'விற்றுத் தீர்ந்தது';

  @override
  String get tripNone => 'இங்கே பயணங்கள் இல்லை.';

  @override
  String get tripLeavesColumn => 'புறப்பாடு';

  @override
  String get tripRoute => 'வழி';

  @override
  String get tripSeatsSold => 'விற்ற இருக்கைகள்';

  @override
  String tripSold(String sold, String count) {
    return '$count இல் $sold';
  }

  @override
  String get tripType => 'வகை';

  @override
  String get tripNext => 'அடுத்த பயணங்கள்';

  @override
  String get tripAll => 'எல்லாப் பயணங்களும்';

  @override
  String get tripEmpty => 'காலியாகத் திரும்புகிறீர்களா?';

  @override
  String get tripEmptyHelp =>
      'திரும்பும் வழியை வெளியிட்டு இருக்கைகளை விற்கவும்.';

  @override
  String get tripDetails => 'பயணம்';

  @override
  String get tripReference => 'குறிப்பு எண்';

  @override
  String get tripStops => 'நிறுத்தங்கள்';

  @override
  String get tripDraftHelp =>
      'இந்தப் பயணத்தை இன்னும் யாரும் பார்க்க முடியாது; வேன் ஒதுக்கப்படவில்லை.';

  @override
  String get tripContinue => 'தொடர்ந்து வெளியிடு';

  @override
  String get tripChange => 'இந்தப் பயணத்தை மாற்று';

  @override
  String get tripUnpublish => 'விற்பனையிலிருந்து எடுத்து மாற்று';

  @override
  String get tripCancel => 'பயணத்தை ரத்து செய்';

  @override
  String get tripCancelSure => 'இந்தப் பயணத்தை நிரந்தரமாக ரத்து செய்யவா?';

  @override
  String get tripReason => 'காரணம்';

  @override
  String get tripOtherDriver => 'வேறு ஓட்டுநர்';

  @override
  String get tripReplace => 'ஓட்டுநரை மாற்று';

  @override
  String get tripReplaceHelp => 'இரு ஓட்டுநர்களுக்கும் செய்தி செல்லும்.';

  @override
  String tripSchedulesFrom(String from, String until) {
    return 'பயண அட்டவணைகள், $from முதல் $until வரை';
  }

  @override
  String get tripScheduleTitle => 'ஒவ்வொரு வேனுக்கும் தனி அட்டவணை';

  @override
  String get tripScheduleRules => 'அட்டவணை சரிபார்ப்பவை';

  @override
  String get tripScheduleRulesHelp =>
      'இரண்டு வேன்கள் ஒரே நேரத்தில் பயணிக்கலாம். ஒரு வேனுக்கோ ஓர் ஓட்டுநருக்கோ ஒரே நேரத்தில் இரண்டு பயணங்கள் இருக்க முடியாது.';

  @override
  String get tripVanAndDriver => 'வேனும் ஓட்டுநரும்';

  @override
  String get tripNotOnSale => 'விற்பனையில் இல்லை';

  @override
  String get tripDayOff => 'விடுமுறை';

  @override
  String get tripFree => 'காலி';

  @override
  String get ownBack => 'பின்செல்';

  @override
  String get errorLeaveTrip =>
      'இந்த நாட்களில் ஓட்டுநருக்குப் பயணம் உள்ளது. முதலில் அதை வேறு ஓட்டுநருக்குக் கொடுக்கவும்.';

  @override
  String get errorAmount => 'ஒரு தொகையை எழுதவும், எ.கா. 4500.';

  @override
  String get errorTripVanBusy =>
      'அந்த நேரத்தில் இந்த வேனுக்கு வேறு பயணம் உள்ளது.';

  @override
  String get errorTripDriverBusy =>
      'அந்த நேரத்தில் இந்த ஓட்டுநருக்கு வேறு பயணம் உள்ளது.';

  @override
  String get errorTripDriver =>
      'அந்த நேரத்தில் ஓய்வாக உள்ள, அங்கீகரிக்கப்பட்ட ஓட்டுநரைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorTripVan =>
      'இந்த வேன் அங்கீகரிக்கப்படவில்லை, அல்லது பயணம் முடியும் முன் ஓர் ஆவணம் காலாவதியாகிறது.';

  @override
  String get errorTripCompany =>
      'பயணங்களை விற்பதற்கு முன் உங்கள் நிறுவனம் அங்கீகரிக்கப்பட வேண்டும்.';

  @override
  String get errorTripTimes =>
      'பயணம் எதிர்காலத்தில், அதிகபட்சம் 180 நாட்களுக்குள் தொடங்க வேண்டும்; 36 மணி நேரத்தைத் தாண்டக்கூடாது.';

  @override
  String get errorTripStops =>
      'நிறுத்தங்களைச் சரிபார்க்கவும். முதலாவது ஏறும் இடம், கடைசி இறங்கும் இடம்; எல்லா நேரங்களும் பயணத்திற்குள்; ஒவ்வோர் இடமும் ஒரு முறை மட்டும்.';

  @override
  String get errorTripChanged =>
      'இந்தப் பயணம் மாறியுள்ளது. பக்கத்தை மீண்டும் ஏற்றவும்.';

  @override
  String get errorTripPassengers =>
      'பயணிகள் இந்தப் பயணத்தை முன்பதிவு செய்துள்ளதால் அதை மாற்ற முடியாது. ரத்து செய்யலாம், அவர்களுக்கு முழுத் தொகையும் திரும்பக் கிடைக்கும்.';

  @override
  String get errorTripSamePlace =>
      'இரண்டு வெவ்வேறு இடங்களைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorTripPlace => 'இடங்களில் ஒன்றை இனி பயன்படுத்த முடியாது.';

  @override
  String get errorTripStopExists =>
      'இந்த ஊரில் இந்தப் பெயரில் ஏற்கனவே ஒரு நிறுத்தம் உள்ளது.';

  @override
  String get errorTripStopTown =>
      'நிறுத்தத்திற்கு ஓர் ஊரைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorTripChooseVan => 'ஒரு வேனைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get errorTripIncomplete =>
      'இன்னும் ஏதோ விடுபட்டுள்ளது. குறியிடப்பட்ட இடங்களைப் பார்க்கவும்.';

  @override
  String get serviceTitle => 'தினசரி சேவைகள்';

  @override
  String get serviceAdd => 'தினசரி சேவையைச் சேர்';

  @override
  String get serviceNew => 'புதிய தினசரி சேவை';

  @override
  String get serviceNone =>
      'உங்களிடம் இன்னும் தினசரி சேவை இல்லை. ஒரு வேன் அதே பாதையில் தொடர்ந்து சென்றால் ஒன்றைச் சேர்க்கவும்.';

  @override
  String serviceName(String from, String to, String time) {
    return '$from முதல் $to வரை, $time';
  }

  @override
  String get serviceRunning => 'இயங்குகிறது';

  @override
  String serviceRunsOn(String days) {
    return 'இயங்கும் நாட்கள்: $days';
  }

  @override
  String get serviceEveryDay => 'தினமும்';

  @override
  String serviceDaysAWeek(String count) {
    return 'வாரத்தில் $count நாட்கள்';
  }

  @override
  String get serviceFirstDay => 'முதல் நாள்';

  @override
  String get serviceLastDay => 'கடைசி நாள் (இருந்தால்)';

  @override
  String get serviceUsualVan => 'வழக்கமான வாகனம்';

  @override
  String get serviceTransfers =>
      'மற்ற நிறுவனங்களின் பயணிகளை இந்தப் பயணங்களுக்கு மாற்றலாம்';

  @override
  String get serviceDriverNote =>
      'வேனின் முதன்மை ஓட்டுநர் ஓட்டுவார். அவர் ஓய்வாக இல்லாதபோது மாற்று ஓட்டுநர் அந்த நாளை எடுப்பார்.';

  @override
  String get serviceChangeNote =>
      'மாற்றங்கள் முன்பதிவு இல்லாத நாட்களுக்கு மட்டும் பொருந்தும். முன்பதிவு உள்ள நாட்கள் அப்படியே இருக்கும்.';

  @override
  String get serviceStart => 'சேவையைத் தொடங்கு';

  @override
  String get serviceSave => 'மாற்றங்களைச் சேமி';

  @override
  String get serviceSaved =>
      'சேமிக்கப்பட்டது. அடுத்த நாட்கள் புதிய திட்டப்படி இயங்கும்.';

  @override
  String get servicePause => 'சேவையை இடைநிறுத்து';

  @override
  String get serviceResume => 'மீண்டும் தொடங்கு';

  @override
  String get serviceNextDays => 'அடுத்த நாட்கள்';

  @override
  String get serviceNoDays => 'விற்பனையில் நாட்கள் இல்லை.';

  @override
  String get serviceDay => 'நாள்';

  @override
  String get serviceState => 'நிலை';

  @override
  String get serviceOpen => 'கிடைக்கும்';

  @override
  String get serviceAsBefore => 'மாற்றத்திற்கு முன்பு இருந்தபடி';

  @override
  String get serviceVanBusy => 'வேனுக்கு வேறு பயணம் உள்ளது';

  @override
  String get serviceNoDriver => 'இந்த வேனின் ஓட்டுநர் எவரும் ஓய்வாக இல்லை';

  @override
  String serviceAllDays(String count) {
    return 'அனைத்து $count நாட்கள்';
  }

  @override
  String get serviceFewerDays => 'குறைந்த நாட்கள்';

  @override
  String get serviceTryAgain => 'விடுபட்ட நாட்களை மீண்டும் முயற்சி செய்';

  @override
  String get errorServiceDays => 'வாரத்தில் ஒரு நாளையாவது தேர்ந்தெடுக்கவும்.';

  @override
  String get errorServiceDates =>
      'கடைசி நாள் கடந்ததாகவோ முதல் நாளுக்கு முன்னரோ இருக்க முடியாது.';

  @override
  String get errorServiceDayFixed =>
      'தினசரி சேவையின் பயணம் அதே நாளில் இருக்க வேண்டும். அதே நாளில் ஒரு நேரத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get leadTitle => 'முழு வேன் வாடகை';

  @override
  String get leadRequests => 'கோரிக்கைகள்';

  @override
  String get leadNone =>
      'உங்கள் வேன்களுக்குப் பொருத்தமான கோரிக்கைகள் இல்லை. புதியவை இங்கே தோன்றும்.';

  @override
  String leadAnswerBy(String time) {
    return '$time க்குள் பதிலளிக்கவும்';
  }

  @override
  String get leadWhen => 'எப்போது';

  @override
  String leadBags(String count) {
    return 'பெரிய பைகள்: $count';
  }

  @override
  String get leadWants => 'விரும்புவது';

  @override
  String get leadDistance => 'தூரம்';

  @override
  String leadKm(String count) {
    return 'சுமார் $count கி.மீ.';
  }

  @override
  String get leadYourPrice => 'உங்கள் விலை';

  @override
  String get leadPrice => 'பயணத்திற்கான விலை, LKR';

  @override
  String get leadWaiting => 'உள்ளடங்கிய காத்திருப்பு, மணிநேரம்';

  @override
  String get leadExtraHour => 'ஒவ்வொரு கூடுதல் மணிநேரம், LKR';

  @override
  String leadGivesWay(String trip, String time) {
    return 'இந்த வேன் இருக்கைகளையும் விற்கிறது: $trip, $time.';
  }

  @override
  String get leadGivesWayHelp =>
      'இன்னும் யாரும் முன்பதிவு செய்யவில்லை. இந்த வாடிக்கையாளர் பணம் செலுத்தும்போது அந்தப் பயணம் இடைநிறுத்தப்படும்; வாடகை உறுதியானதும் நீக்கப்படும்.';

  @override
  String get leadFuel => 'எரிபொருள் உள்ளடங்கியது';

  @override
  String get leadTolls => 'சுங்கக் கட்டணம் உள்ளடங்கியது';

  @override
  String get leadParking => 'வாகன நிறுத்தக் கட்டணம் உள்ளடங்கியது';

  @override
  String get leadSend => 'விலையை அனுப்பு';

  @override
  String get leadDismiss => 'ஆர்வமில்லை';

  @override
  String get leadNoVan =>
      'இந்தப் பயணத்திற்கு உங்கள் வேன் அல்லது ஓட்டுநர் யாரும் கிடைக்கவில்லை.';

  @override
  String leadSent(String time) {
    return 'விலை அனுப்பப்பட்டது. வாடிக்கையாளர் $time வரை ஏற்கலாம்.';
  }

  @override
  String get leadPaying =>
      'வாடிக்கையாளர் உங்கள் விலையை ஏற்று பணம் செலுத்துகிறார்.';

  @override
  String get leadWon =>
      'வாடிக்கையாளர் உங்கள் வேனை எடுத்துக்கொண்டார். பயணம் உங்கள் பட்டியலில் உள்ளது.';

  @override
  String get leadLost => 'வாடிக்கையாளர் இந்த விலையை ஏற்கவில்லை.';

  @override
  String get leadWithdraw => 'விலையைத் திரும்பப் பெறு';

  @override
  String get leadPillSent => 'விலை அனுப்பப்பட்டது';

  @override
  String get leadPillPaying => 'செலுத்தப்படுகிறது';

  @override
  String get leadPillWon => 'வாடகைக்கு எடுக்கப்பட்டது';

  @override
  String get leadPillLost => 'ஏற்கப்படவில்லை';

  @override
  String get errorLeadAnswered =>
      'இந்தப் பயணத்திற்கு ஏற்கனவே விலை அனுப்பியுள்ளீர்கள்.';

  @override
  String get errorLeadTaken =>
      'வாடிக்கையாளர் இந்த விலையைச் செலுத்துகிறார். திரும்பப் பெற முடியாது.';

  @override
  String get errorLeadWaiting => '0 முதல் 12 வரை ஓர் எண்ணை உள்ளிடவும்.';

  @override
  String get extraWhat => 'இது எதற்காக?';

  @override
  String get extraAmount => 'தொகை, LKR';

  @override
  String get extraNote => 'பயணிக்குச் சிறு குறிப்பு';

  @override
  String get extraMust =>
      'பயணி இதை ஏற்க வேண்டும். அவர் செயலியில் செலுத்துவார்.';

  @override
  String get extraSend => 'பயணிக்கு அனுப்பு';

  @override
  String get extraBack => 'திரும்பப் பெறு';

  @override
  String get extraAsked => 'பயணிக்காகக் காத்திருக்கிறது';

  @override
  String get errorExtraInput =>
      'எதற்காக என்பதைத் தேர்ந்து, தொகையையும் சிறு குறிப்பையும் எழுதவும்.';

  @override
  String get errorExtraLate =>
      'வந்து சேர்ந்த ஒரு நாள் வரை மட்டுமே கூடுதல் கட்டணங்களை அனுப்பலாம்.';

  @override
  String get errorExtraMany =>
      'மற்ற கட்டணங்களுக்குப் பயணி பதிலளிக்கும் வரை காத்திருக்கவும்.';

  @override
  String extraMost(String kind, String amount) {
    return '$kind, அதிகபட்சம் $amount';
  }

  @override
  String get errorExtraOff => 'கூடுதல் கட்டணங்கள் தற்போது நிறுத்தப்பட்டுள்ளன.';

  @override
  String get errorExtraKind => 'இந்த வகைக் கூடுதல் கட்டணத்திற்கு அனுமதி இல்லை.';

  @override
  String get errorExtraHigh =>
      'இந்த வகைக்கு அனுமதிக்கப்பட்டதை விடத் தொகை அதிகம்.';

  @override
  String get moveTitle => 'பயணிகளை வேறு வேனுக்கு மாற்றவும்';

  @override
  String moveFrom(String company) {
    return '$company பயணிகளை மாற்றவும்';
  }

  @override
  String get moveWhich => 'அவர்கள் எந்த வேனுக்கு மாறுகிறார்கள்?';

  @override
  String moveTarget(String time, String sold, String seats, String free) {
    return 'புறப்படுவது $time. விற்றது: $seats இல் $sold. காலி: $free.';
  }

  @override
  String moveNotPossible(String company, String free, String count) {
    return '$company தேர்ந்தெடுக்க முடியாது. அதன் காலி இருக்கைகள் ($free) உங்கள் பயணிகளுக்கு ($count) பொருந்தவில்லை.';
  }

  @override
  String get moveWho => 'மாறும் பயணிகள்';

  @override
  String get moveBooking => 'பதிவு';

  @override
  String get moveSeatNow => 'தற்போதைய இருக்கை';

  @override
  String get moveSeatNew => 'புதிய இருக்கை';

  @override
  String get moveFew => 'சில இருக்கைகளே விற்றன';

  @override
  String get moveMinimum => 'இயங்கக் குறைந்தபட்ச எண்ணிக்கை';

  @override
  String get moveUntil => 'மாற்றக்கூடிய கடைசி நேரம்';

  @override
  String moveUntilHelp(String hours) {
    return 'இது இந்தப் பயணம் புறப்படுவதற்கு $hours மணி நேரம் முன்பு.';
  }

  @override
  String get moveHappens => 'என்ன நடக்கும்';

  @override
  String get moveWith => 'அவர்கள் பயணிப்பது';

  @override
  String get moveExtra => 'வாடிக்கையாளர் கூடுதலாகச் செலுத்துவது';

  @override
  String get moveGetMoved => 'மாற்றினால் உங்களுக்குக் கிடைப்பது';

  @override
  String get moveGetRuns => 'பயணம் நடந்தால் உங்களுக்குக் கிடைப்பது';

  @override
  String get moveTell =>
      'அவர்களுக்கு உடனே புதிய இருக்கைகள், ஒரு செய்தி, புதிய டிக்கெட் கிடைக்கும். கூடுதலாக எதுவும் செலுத்த வேண்டாம்.';

  @override
  String moveTellBoth(String time) {
    return '$time வரை ஒவ்வொரு பயணியும் வேறு பயணத்தைத் தேர்ந்தெடுக்கலாம், அல்லது மறுத்துப் பணத்தைத் திரும்பப் பெறலாம்.';
  }

  @override
  String moveTellRefuse(String time) {
    return '$time வரை ஒவ்வொரு பயணியும் மறுத்துப் பணத்தைத் திரும்பப் பெறலாம்.';
  }

  @override
  String moveTellOther(String time) {
    return '$time வரை ஒவ்வொரு பயணியும் வேறு பயணத்தைத் தேர்ந்தெடுக்கலாம்.';
  }

  @override
  String get moveSilentTravel => 'பதில் இல்லை என்றால் அவர்கள் பயணிப்பார்கள்.';

  @override
  String get moveSilentRefund =>
      'பதில் இல்லை என்றால் பணம் திருப்பித் தரப்படும்.';

  @override
  String moveButton(String count) {
    return 'பயணிகளை மாற்று: $count';
  }

  @override
  String get moveRun => 'திட்டமிட்டபடி பயணத்தை நடத்து';

  @override
  String get moveLeave => 'பயணத்தை அப்படியே விடு';

  @override
  String get moveDone =>
      'பயணிகளுக்கு மற்ற வேனில் இருக்கைகளும் புதிய டிக்கெட்டுகளும் உள்ளன.';

  @override
  String moveOpen(String count) {
    return 'இன்னும் பதிலளிக்காதவர்கள்: $count';
  }

  @override
  String get moveAnswers => 'பதில்கள்';

  @override
  String get moveBefore => 'முன்பு';

  @override
  String get moveNow => 'இப்போது';

  @override
  String get moveAnswer => 'பதில்';

  @override
  String moveCompanySeat(String company, String seat) {
    return '$company, இருக்கை $seat';
  }

  @override
  String get moveAccepted => 'ஏற்றார்';

  @override
  String moveCanRefuse(String time) {
    return '$time வரை பதிலளிக்கலாம்';
  }

  @override
  String get moveChoseOther => 'வேறு பயணத்தைத் தேர்ந்தெடுத்தார்';

  @override
  String get moveRefused => 'மறுத்தார், பணம் திரும்பப் பெறுவார்';

  @override
  String get moveNoAnswer => 'பதில் இல்லை';

  @override
  String get moveRules => 'ஒவ்வொரு பதிலும் என்ன செய்யும்';

  @override
  String get moveYes => 'ஆம்';

  @override
  String get moveTravels => 'புதிய வேனில் பயணிப்பார்';

  @override
  String get moveOther => 'வேறு பயணம்';

  @override
  String get moveOtherMeans => 'அதே வழி, அதே நாள், கூடுதல் செலவில்லை';

  @override
  String get moveRefund => 'பணம் திருப்புதல்';

  @override
  String moveRefundMeans(String percent) {
    return '$percent% திரும்பக் கிடைக்கும்';
  }

  @override
  String get moveClosed =>
      'இந்தப் பயணம் மூடப்பட்டது. அதன் வேனும் ஓட்டுநரும் மீண்டும் காலியாக உள்ளனர்.';

  @override
  String get moveOff => 'பயணிகளை மாற்றும் வசதி இன்னும் இயக்கப்படவில்லை.';

  @override
  String get moveNotOnSale =>
      'இந்தப் பயணம் விற்பனையில் இல்லை, எனவே யாரையும் மாற்ற முடியாது.';

  @override
  String get moveNobody => 'இந்தப் பயணத்தில் யாரும் இருக்கை பதிவு செய்யவில்லை.';

  @override
  String get moveTooLate =>
      'இந்தப் பயணத்தின் பயணிகளை மாற்ற நேரம் கடந்துவிட்டது.';

  @override
  String get moveNoTrip =>
      'இந்த வழியில், இந்த நாளில் வேறு எந்த வேனிலும் போதுமான காலி இருக்கைகள் இல்லை.';

  @override
  String get moveGetsOn => 'ஏறும் இடம்';

  @override
  String get moveYouReceive => 'உங்களுக்குக் கிடைப்பது';

  @override
  String get moveMovedHere => 'இங்கு மாற்றப்பட்டவர்';

  @override
  String get moveReceiveHelp =>
      'மாற்றப்பட்ட பயணிக்கு உங்கள் இருக்கை விலை கிடைக்கும், அல்லது முதல் தரகுக்குப் பின் மீதமுள்ளது குறைவாக இருந்தால் அது கிடைக்கும். நாங்கள் ஒருபோதும் இருமுறை தரகு எடுப்பதில்லை.';

  @override
  String tripCancelRefund(String count) {
    return 'இந்தப் பயணத்தை நிரந்தரமாக ரத்து செய்யவா? பயணிகள்: $count. அனைவருக்கும் முழுத் தொகையும் திரும்பக் கிடைக்கும், இந்தப் பயணத்தில் உங்களுக்கு வருமானம் இல்லை.';
  }

  @override
  String get tripRun => 'தொடக்கமும் முடிவும்';

  @override
  String get tripRunHelp =>
      'ஓட்டுநர் இதை ஓட்டுநர் செயலியில் செய்வார். ஓட்டுநரால் முடியாவிட்டால் நீங்கள் இங்கே செய்யலாம். முடிந்த பயணங்களுக்கு மட்டுமே உங்களுக்குப் பணம் கிடைக்கும்.';

  @override
  String get tripStarted => 'தொடங்கியது';

  @override
  String get tripEnded => 'முடிந்தது';

  @override
  String get tripNotFinished => 'இன்னும் முடிக்கவில்லை';

  @override
  String get earnDownload => 'அறிக்கையைப் பதிவிறக்கு';

  @override
  String get earnBankLink => 'எனது வங்கிக் கணக்கிற்குச் செல்';

  @override
  String get earnBankChange => 'கணக்கை மாற்று';

  @override
  String get earnReturnedHelp =>
      'வங்கி இந்தப் பணத்தைத் திருப்பி அனுப்பியது. உங்கள் வங்கிக் கணக்கைச் சரிபார்க்கவும். பின்னர் மீண்டும் அனுப்புவோம்.';

  @override
  String get cashPill => 'பணமாகச் செலுத்துகிறார்';

  @override
  String get cashTaken => 'பெற்றவர்';

  @override
  String get cashRecord => 'பணத்தைப் பதிவு செய்';

  @override
  String get cashRecordHelp =>
      'உங்கள் ஓட்டுநர் ஓட்டுநர் செயலியில் பணத்தைப் பதிவு செய்கிறார். அது முடியாதபோது மட்டும் இங்கே பதிவு செய்யவும்.';

  @override
  String get cashCorrect => 'திருத்து';

  @override
  String get cashCorrectHelp =>
      'அதன் பிறகு இந்தப் பதிவு கணக்கில் வராது. பயணிக்கு ஒரு செய்தி செல்லும். பிறகு சரியான தொகையைப் பதிவு செய்யவும்.';

  @override
  String cashCorrectWhy(String receipt) {
    return '$receipt ஏன் தவறானது?';
  }

  @override
  String get cashCorrectYes => 'இந்தப் பதிவைத் திரும்பப் பெறு';

  @override
  String cashCorrected(String reason) {
    return 'திருத்தப்பட்டது: $reason';
  }

  @override
  String get errorCashReason => 'பதிவு ஏன் தவறானது என்று எழுதவும்.';

  @override
  String get errorCashSettled =>
      'இந்தப் பணம் ஏற்கனவே ஒரு கொடுப்பனவில் உள்ளது. உதவிக் குழுவிடம் கேட்கவும்.';

  @override
  String get cashShort =>
      'தரகுக் கட்டணம் அட்டைப் பணத்தை விட அதிகமானால், மீதி அடுத்த கொடுப்பனவிலிருந்து எடுக்கப்படும்.';

  @override
  String get boardMissedYes => 'ஆம், இந்தப் பயணி வரவில்லை';

  @override
  String get askedTitle => 'ஒரு முறைப்பாடு பற்றிய கேள்வி';

  @override
  String get askedTeam => 'எங்கள் குழு';

  @override
  String get askedYou => 'நீங்கள்';

  @override
  String get askedReply => 'உங்கள் தரப்பில் என்ன நடந்தது?';

  @override
  String get askedHelp => 'இதை எங்கள் குழு மட்டுமே படிக்கும், பயணி அல்ல.';

  @override
  String get askedClosed =>
      'இது முடிவு செய்யப்பட்டது. பணம் திரும்பச் சென்றால் உங்களுக்கு அறிவிப்பு வரும்.';

  @override
  String get askedBooking => 'பதிவு';

  @override
  String get bookingsTitle => 'முன்பதிவுகள்';

  @override
  String get bookingsEvery => 'ஒவ்வொரு முன்பதிவும் அதன் பணமும்';

  @override
  String get bookingsNone => 'உங்களுக்கு இன்னும் முன்பதிவுகள் இல்லை.';

  @override
  String get bookingsHelp =>
      'பயணி எங்களுக்குப் பணம் செலுத்துகிறார். நாங்கள் கமிஷனை வைத்துக்கொண்டு, பயணத்திற்குப் பிறகு மீதியை உங்கள் வங்கிக்கு அனுப்புகிறோம். ரொக்கமாக இருந்தால், கட்டணம் உங்கள் ஓட்டுநரிடம் இருக்கும்; கமிஷனை அடுத்த கொடுப்பனவில் கழிப்போம்.';

  @override
  String get bookingsWho => 'பயணி';

  @override
  String bookingsSeats(String name, String count) {
    return '$name, இருக்கைகள்: $count';
  }

  @override
  String bookingsVan(String name) {
    return '$name, முழு வேன்';
  }

  @override
  String get bookingsAway => 'வேறு நிறுவனத்திற்கு மாற்றப்பட்டது';

  @override
  String get bookingsCash => 'ரொக்கம்';

  @override
  String get bookingsMore => 'பழைய முன்பதிவுகளைக் காட்டு';

  @override
  String get layoutChoose => 'இருக்கை அமைப்பைத் தேர்வு செய்யவும்';

  @override
  String get layoutStandard => 'சாதாரண வேன்';

  @override
  String get layoutStandardHelp =>
      'எல்லா பயணி இருக்கைகளையும் முன்பதிவு செய்யலாம்';

  @override
  String get layoutBus => 'பஸ் வகை வேன்';

  @override
  String get layoutBusHelp => 'கடைசி வரிசை கிடைக்காது';

  @override
  String get layoutNone => 'இருக்கைகள் இல்லை, முழு வேன் மட்டும்';

  @override
  String get layoutNoneHelp =>
      'முன் இருக்கை மட்டும். பயணிகள் முழு வேனையும் வாடகைக்கு எடுப்பார்கள்';

  @override
  String get layoutCustom => 'சொந்த அமைப்பு';

  @override
  String get layoutCustomHelp =>
      'முதலில் சேமிக்கவும், பிறகு இருக்கைகளை அமைத்து எவை கிடைக்கும் என்று தேர்வு செய்யவும்';

  @override
  String layoutCounts(String open, String closed) {
    return '$open கிடைக்கும், $closed கிடைக்காது';
  }

  @override
  String get layoutStartFrom => 'இதிலிருந்து தொடங்கவும்';

  @override
  String get openSeatsTitle => 'இந்தப் பயணத்தில் கிடைக்கும் இருக்கைகள்';

  @override
  String get openSeatsHelp =>
      'இந்தப் பயணத்தில் ஒரு இருக்கையை கிடைக்காததாக்க அல்லது மீண்டும் கிடைக்கச் செய்ய அதைத் தட்டவும். வேனின் அமைப்பு மாறாது.';

  @override
  String get openSeatsBookedStay => 'முன்பதிவான இருக்கைகள் மாறாது.';

  @override
  String get openSeatsAsVan => 'வேனில் உள்ளபடி';

  @override
  String get openSeatsOwn => 'இந்தப் பயணத்துக்குத் தேர்வு செய்தது';

  @override
  String get openSeatsSave => 'இருக்கைகளைச் சேமிக்கவும்';

  @override
  String get openSeatsChoice => 'இருக்கைத் தேர்வு';

  @override
  String get openSeatsPlan => 'இருக்கை வரைபடம்';

  @override
  String get seatsAvailable => 'கிடைக்கும் இருக்கைகள்';

  @override
  String get seatsUnavailable => 'கிடைக்காத இருக்கைகள்';

  @override
  String get seatsBooked => 'முன்பதிவான இருக்கைகள்';

  @override
  String get seatsHeld => 'இப்போது பணம் செலுத்தப்படுகிறது';

  @override
  String get seatsLeft => 'மீதமுள்ள இருக்கைகள்';

  @override
  String get seatsNobody => 'எதுவும் இல்லை';

  @override
  String get errorSeatInUse =>
      'இந்த இருக்கைகளில் ஒன்றை ஒருவர் முன்பதிவு செய்துள்ளார் அல்லது செய்கிறார். அது மாறாது.';

  @override
  String get errorSeatsChanged =>
      'வேனின் இருக்கைகள் மாறிவிட்டன. இந்தப் பயணத்தின் இருக்கைகளை மீண்டும் தேர்வு செய்யவும்.';

  @override
  String get errorSeatsFixed =>
      'இந்தப் பயணத்தின் இருக்கைகளை இனி மாற்ற முடியாது.';

  @override
  String get errorNoSeatsOpen => 'குறைந்தது ஒரு இருக்கையாவது கிடைக்க வேண்டும்.';

  @override
  String get errorNoSeats =>
      'இந்த வேனில் தனித்தனியாக விற்க இருக்கைகள் இல்லை. முழு வேன் வாடகை மட்டும் என்பதைத் தேர்வு செய்யவும்.';

  @override
  String get layoutCustomApp =>
      'இதைத் தேர்வு செய்து சேமிக்கவும். பிறகு நிறுவன இணையதளத்தில் இருக்கைகளை அமைக்கவும்';

  @override
  String get ownReviews => 'மதிப்புரைகள்';

  @override
  String get ownReviewsAll => 'அனைத்து மதிப்புரைகள்';

  @override
  String ownReviewsStars(String stars) {
    return '$stars நட்சத்திரங்கள்';
  }

  @override
  String get ownReviewsLow => '3 நட்சத்திரங்கள் அல்லது குறைவு';

  @override
  String get ownReviewsNewest => 'புதியவை முதலில்';

  @override
  String get ownReviewsNone => 'இங்கே இன்னும் மதிப்புரைகள் இல்லை.';

  @override
  String get ownReviewsNoComment => 'கருத்து இல்லை';

  @override
  String get ownReviewsRating => 'உங்கள் மதிப்பீடு';

  @override
  String get ownReviewsVans => 'ஒவ்வொரு வேனுக்கும்';

  @override
  String get ownReviewsHow => 'மதிப்புரைகள் எப்படி இயங்குகின்றன';

  @override
  String get ownReviewsHowText =>
      'ஒரு பயணி ஒவ்வொரு முன்பதிவுக்கும், பயணத்திற்குப் பிறகு ஒரு மதிப்புரை எழுதலாம். வேனைத் தேர்ந்தெடுக்கும்போது வாடிக்கையாளர்கள் உங்கள் மதிப்பீட்டைப் பார்ப்பார்கள். மதிப்புரையை நீங்கள் மாற்றவோ நீக்கவோ முடியாது.';

  @override
  String get ownSettings => 'அமைப்புகள்';

  @override
  String get ownSettingsProfile => 'நிறுவன விவரம்';

  @override
  String get ownSettingsName => 'வாடிக்கையாளர்கள் பார்க்கும் பெயர்';

  @override
  String get ownSettingsNameHelp =>
      'ஒவ்வொரு பயணத்திலும் சீட்டிலும் வாடிக்கையாளர்கள் இந்தப் பெயரைப் பார்ப்பார்கள். உங்கள் ஆவணங்களுடன் நாங்கள் சரிபார்த்ததால், எங்கள் குழு மட்டுமே இதை மாற்ற முடியும்.';

  @override
  String get ownSettingsPhone => 'தொடர்பு எண்';

  @override
  String get ownSettingsPhoneHelp =>
      'எங்கள் குழு இந்த எண்ணை அழைக்கும். வாடிக்கையாளர்கள் இதைப் பார்க்க மாட்டார்கள்.';

  @override
  String get ownSettingsTell => 'எனக்குத் தெரிவிக்க வேண்டியவை';

  @override
  String get ownSettingsBookings => 'புதிய அல்லது ரத்து செய்யப்பட்ட முன்பதிவு';

  @override
  String get ownSettingsFew => 'குறைவான முன்பதிவுகள் உள்ள பயணம், முந்தைய நாள்';

  @override
  String get ownSettingsHire => 'புதிய முழு வேன் வாடகைக் கோரிக்கை';

  @override
  String get ownSettingsPapers => 'ஆவணம் அல்லது உரிமம் விரைவில் முடிவடைகிறது';

  @override
  String get ownSettingsReviews => 'புதிய மதிப்புரை';

  @override
  String get ownSettingsAlways =>
      'உள்நுழைவுக் குறியீடுகளும், கொடுப்பனவுகள், அவசரநிலைகள், மாற்றப்பட்ட பயணிகள், உங்கள் வங்கிக் கணக்கு பற்றிய செய்திகளும் எப்போதும் வரும்.';

  @override
  String get ownSettingsPlatform => 'தளம் நிர்ணயித்தவை';

  @override
  String get ownSettingsCommission => 'தரகு';

  @override
  String get ownSettingsRefund => 'பயணி ரத்து செய்யும்போது திரும்பக் கிடைப்பது';

  @override
  String ownSettingsFrom(String hours, String percent) {
    return 'புறப்படுவதற்கு $hours மணி நேரம் அல்லது அதற்கு முன்: $percent%';
  }

  @override
  String ownSettingsLater(String percent) {
    return 'அதற்குப் பிறகு: $percent%';
  }

  @override
  String get ownSettingsRulesHelp =>
      'புதிய முன்பதிவுகளுக்கு. ஏற்கனவே உள்ள முன்பதிவுகள் அவை செய்யப்பட்டபோது இருந்த விதிகளையே பின்பற்றும்.';

  @override
  String get ownSettingsAccount => 'உங்கள் பெயர், மொழி, வெளியேறுதல்';

  @override
  String ownTodoFew(String trip, String sold, String count) {
    return '$trip: $count இருக்கைகளில் $sold மட்டுமே விற்பனையாகியுள்ளன';
  }

  @override
  String ownTodoHire(String count) {
    return 'உங்கள் விலைக்காகக் காத்திருக்கும் பயணிகள்: $count';
  }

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

  @override
  String get rideMine => 'என் காரில் பயணங்கள்';

  @override
  String get rideNew => 'பயணத்தை உருவாக்குங்கள்';

  @override
  String get rideClosedOwner =>
      'கார் பகிர்வு இன்னும் திறக்கவில்லை. இப்போது பயணங்களைத் தயாரித்து, திறந்ததும் வெளியிடுங்கள்.';

  @override
  String get rideNone => 'உங்களுக்கு இன்னும் பயணங்கள் இல்லை.';

  @override
  String get rideWeekly => 'வாராந்தப் பயணங்கள்';

  @override
  String get rideWeeklyOne => 'வாராந்தப் பயணம்';

  @override
  String get rideOften => 'எத்தனை முறை?';

  @override
  String get rideOnce => 'ஒரு வழி';

  @override
  String get rideOnceHelp => 'இந்தப் பயணம் மட்டும்';

  @override
  String get rideReturn => 'திரும்பும் பயணத்துடன்';

  @override
  String get rideReturnHelp => 'இரண்டு பயணங்கள், தனித்தனியாக முன்பதிவு';

  @override
  String get rideWeek => 'ஒவ்வொரு வாரமும்';

  @override
  String get rideWeekHelp => 'ஒவ்வொரு வாரமும் அதே நாட்கள், அதே நேரம்';

  @override
  String get rideBackDay => 'திரும்பும் திகதி';

  @override
  String get rideBackLeaves => 'திரும்பப் புறப்படும் நேரம்';

  @override
  String get rideMonFri => 'திங்கள் முதல் வெள்ளி வரை';

  @override
  String get rideSatSun => 'சனி, ஞாயிறு';

  @override
  String get rideStops => 'வழியில் நிறுத்தங்கள்';

  @override
  String rideStop(String number) {
    return 'நிறுத்தம் $number';
  }

  @override
  String get rideStopAdd => 'நிறுத்தம் சேர்க்கவும்';

  @override
  String get rideStopOn => 'இங்கே ஏறலாம்';

  @override
  String get rideStopOff => 'இங்கே இறங்கலாம்';

  @override
  String get rideCar => 'கார்';

  @override
  String get rideSeats => 'நீங்கள் வழங்கும் இருக்கைகள்';

  @override
  String rideUpTo(String count) {
    return 'அதிகபட்சம் $count';
  }

  @override
  String get rideDetour => 'அதிகபட்ச சுற்றுவழி, கி.மீ.';

  @override
  String get rideBags => 'ஒருவருக்குப் பைகள்';

  @override
  String get rideBagKg => 'ஒரு பையின் எடை, கிலோ';

  @override
  String get rideWishes => 'உங்கள் விருப்பங்கள்';

  @override
  String get rideOwnerWishes => 'உரிமையாளரின் விருப்பங்கள்';

  @override
  String get rideNoSmoking => 'புகைபிடிக்கக் கூடாது';

  @override
  String get ridePets => 'செல்லப்பிராணிகளை அழைத்து வரலாம்';

  @override
  String get rideQuiet => 'அமைதியான பயணம்';

  @override
  String get rideWomen => 'பெண் பயணிகள் மட்டும்';

  @override
  String get ridePrice => 'ஒவ்வொரு இருக்கைக்கும் உங்கள் விலை';

  @override
  String get ridePriceHelp =>
      'பயணத்தை வெளியிடும் முன் விலையைச் சரிபார்க்கவும். பின்னர் அதை மாற்ற முடியாது.';

  @override
  String get ridePriceFixed => 'நீங்கள் பணம் செலுத்திய பிறகு விலை மாறாது.';

  @override
  String get ridePricePlan => 'ஏற்கனவே வெளியிடப்பட்ட நாட்களின் விலை மாறாது.';

  @override
  String get ridePublished => 'வெளியிடப்பட்டது';

  @override
  String get rideDraftHelp =>
      'பயணிகளுக்கு இந்தப் பயணம் இன்னும் தெரியாது. காரும் ஒதுக்கப்படவில்லை.';

  @override
  String get rideEdit => 'பயணத்தை மாற்றவும்';

  @override
  String get rideSeatsSave => 'இருக்கைகளை மாற்றவும்';

  @override
  String get rideSkip => 'இந்த நாளைத் தவிர்க்கவும்';

  @override
  String get rideSkipSure =>
      'இந்த நாளைத் தவிர்க்கவா? மீண்டும் கொண்டுவர முடியாது.';

  @override
  String get rideSkipped => 'இந்த நாளைத் தவிர்க்கிறீர்கள்';

  @override
  String get rideEnd => 'வாராந்தப் பயணத்தை முடிக்கவும்';

  @override
  String get rideEndSure =>
      'இந்த வாராந்தப் பயணத்தை முடிக்கவா? வரும் நாட்கள் விற்பனையிலிருந்து நீக்கப்படும்.';

  @override
  String rideSeatsPrice(String count, String price) {
    return '$count இருக்கைகள், ஒவ்வொன்றும் $price';
  }

  @override
  String rideNotPublished(String reason) {
    return 'வெளியிடப்படவில்லை: $reason';
  }

  @override
  String get rideSomebody => 'பயணி';

  @override
  String get errorRidePast => 'புறப்படும் நேரம் கடந்துவிட்டது.';

  @override
  String get errorRideClosed =>
      'இந்த நாளுக்குக் கார் பகிர்வு இன்னும் திறக்கவில்லை.';

  @override
  String get errorRideOwner =>
      'நீங்கள் இன்னும் கார் உரிமையாளராக அனுமதிக்கப்படவில்லை.';

  @override
  String get errorRideCar =>
      'இந்தக் கார் இன்னும் அனுமதிக்கப்படவில்லை, அல்லது பயன்பாட்டில் இல்லை.';

  @override
  String get errorRidePapers =>
      'காரின் காப்பீடு அல்லது வருவாய் உரிமம் பயணத்திற்கு முன் முடிகிறது.';

  @override
  String get errorRideDriver =>
      'உங்கள் ஓட்டுநர் உரிமம் இன்னும் அனுமதிக்கப்படவில்லை.';

  @override
  String get errorRideLicence =>
      'உங்கள் ஓட்டுநர் உரிமம் பயணத்திற்கு முன் முடிகிறது.';

  @override
  String get errorRideAway => 'அந்த நேரத்தில் உங்களுக்கு விடுமுறை.';

  @override
  String get errorRideBusy =>
      'அந்த நேரத்தில் உங்களுக்கோ இந்தக் காருக்கோ வேறு பயணம் உள்ளது.';

  @override
  String get errorRideSeats => 'இந்தக் கார் இவ்வளவு இருக்கைகளை வழங்க முடியாது.';

  @override
  String get errorRideDetour => 'சுற்றுவழி அனுமதித்ததை விட நீளமானது.';

  @override
  String get errorRideLow => 'விலை அனுமதித்ததை விடக் குறைவு.';

  @override
  String get errorRideHigh => 'விலை அனுமதித்ததை விட அதிகம்.';

  @override
  String get errorRideBack => 'திரும்பும் பயணம் வந்து சேர்ந்த பிறகே தொடங்கும்.';

  @override
  String get errorRideStops =>
      'நிறுத்தங்களைச் சரிபாருங்கள். பயண வரிசையில், ஒவ்வொரு இடமும் ஒரு முறை, அங்கே ஏற அல்லது இறங்க வேண்டும்.';

  @override
  String errorRideNumber(String from, String to) {
    return '$from முதல் $to வரை ஒரு எண்ணை உள்ளிடுங்கள்.';
  }

  @override
  String get errorRideCarNone => 'ஒரு காரைத் தேர்ந்தெடுங்கள்.';

  @override
  String get errorRideUnregistered =>
      'முதலில் கார் உரிமையாளர் பதிவை அனுப்புங்கள்.';

  @override
  String get rideTitle => 'உங்கள் வழியில் ஒரு காரைப் பகிருங்கள்';

  @override
  String get rideFind => 'கார் தேடுங்கள்';

  @override
  String rideCount(String people, String count) {
    return '$people பேருக்கு இடமுள்ள கார்கள்: $count';
  }

  @override
  String get rideNoneFound => 'இந்த நாளில் காலி இருக்கைகளுடன் கார்கள் இல்லை';

  @override
  String get rideNoneHelp => 'வேறு நாளைப் பாருங்கள், அல்லது வேன் தேடுங்கள்.';

  @override
  String get rideNoneFiltered =>
      'இந்த வடிகட்டிகளுக்கு எந்தக் காரும் பொருந்தவில்லை';

  @override
  String get rideClosedTitle => 'கார் பகிர்வு விரைவில் திறக்கும்';

  @override
  String get rideClosedHelp => 'நீங்கள் இன்னும் காரை முன்பதிவு செய்ய முடியாது.';

  @override
  String get rideVanInstead => 'பதிலாக வேன் இருக்கையை முன்பதிவு செய்யுங்கள்';

  @override
  String rideSeatsLeft(String free, String count) {
    return '$count இல் $free இருக்கைகள் உள்ளன';
  }

  @override
  String rideOwnerPhoto(String name) {
    return '$name அவர்களின் படம்';
  }

  @override
  String get rideInCar => 'காரில்';

  @override
  String rideSince(String date) {
    return '$date முதல் பகிர்கிறார்';
  }

  @override
  String get rideCheckedByUs => 'நாங்கள் சரிபார்த்தவை';

  @override
  String get rideCheckedList =>
      'அடையாளம், ஓட்டுநர் உரிமம், வாகனக் காப்பீடு, வருவாய் உரிமம்';

  @override
  String get ridePrivate =>
      'இது தனியார் கார், வாடகைக் கார் அல்ல. உரிமையாளர் எப்படியும் இந்தப் பயணத்தைச் செய்கிறார்.';

  @override
  String rideBagsEach(String count) {
    return 'ஒருவருக்கு $count';
  }

  @override
  String rideBagsKg(String count, String kg) {
    return 'ஒருவருக்கு $count, ஒவ்வொன்றும் $kg கிலோ';
  }

  @override
  String get rideLuggage => 'பயணப் பொதிகள்';

  @override
  String rideBackToAll(String day) {
    return '$day அன்று எல்லாக் கார்களும்';
  }

  @override
  String get rideGone =>
      'இந்தப் பயணத்தை இனி முன்பதிவு செய்ய முடியாது. வேறு காரைத் தேடுங்கள்.';

  @override
  String get rideKept => 'கிடைக்காது';

  @override
  String get rideSeatFree => 'கிடைக்கும்';

  @override
  String get rideSeatPending => 'நிலுவையில்';

  @override
  String get rideSeatColours => 'நிறங்களின் பொருள்';

  @override
  String get rideLadies => 'பெண்களுக்கான இருக்கைகள்';

  @override
  String get rideLadiesHelp =>
      'பெண்கள் மட்டும் முன்பதிவு செய்யக்கூடிய இருக்கையைத் தட்டவும். அனைவருக்கும் திறக்க மீண்டும் தட்டவும்.';

  @override
  String get rideBook => 'இந்த இருக்கைகளை முன்பதிவு செய்யவும்';

  @override
  String get rideHoldNote =>
      'நீங்கள் பணம் செலுத்தும் சில நிமிடங்களுக்கு உங்கள் இருக்கைகள் ஒதுக்கப்படும்.';

  @override
  String get rideAllWomenNeeded =>
      'இந்த உரிமையாளர் பெண்களை மட்டுமே ஏற்றுகிறார். வேறு காரைத் தேடவும்.';

  @override
  String get rideNames =>
      'இந்தக் காரின் உரிமையாளர் எத்தனை பெண்கள், ஆண்கள் பயணிக்கிறார்கள் என்பதை மட்டுமே பார்ப்பார். பயணத்துக்கு முன் எங்கள் குழு பெயர்கள், எண்கள், இடங்களை உரிமையாளருக்குக் காட்டும்.';

  @override
  String get rideFee => 'சேவைக் கட்டணம்';

  @override
  String rideBookedCar(String plate, String owner) {
    return 'கார் $plate, உரிமையாளர் $owner';
  }

  @override
  String rideCallOwner(String phone) {
    return 'உரிமையாளரை அழைக்கவும்: $phone';
  }

  @override
  String get rideTicket => 'உங்கள் டிக்கெட்';

  @override
  String get rideTicketShow => 'எனது டிக்கெட்டைக் காட்டு';

  @override
  String get rideTicketHelp =>
      'இதை உரிமையாளரிடம் காட்டவும். இது ஒருமுறை மட்டுமே செல்லும். ஏறும் முன் வாகன எண்ணைச் சரிபார்க்கவும்.';

  @override
  String get rideBooked => 'எனது கார் பயணங்கள்';

  @override
  String get rideBookedNone => 'நீங்கள் இன்னும் கார் முன்பதிவு செய்யவில்லை.';

  @override
  String get rideVanTrips => 'வேன் முன்பதிவுகள் எனது பயணங்களில் உள்ளன';

  @override
  String rideSold(String booked, String count) {
    return '$count இருக்கைகளில் $booked முன்பதிவாகியுள்ளன';
  }

  @override
  String get ridePeople => 'பயணிகள்';

  @override
  String get ridePeopleNone =>
      'இன்னும் யாரும் இருக்கைக்குப் பணம் செலுத்தவில்லை.';

  @override
  String ridePaying(String count) {
    return 'இப்போது ஒருவர் பணம் செலுத்தும் இருக்கைகள்: $count';
  }

  @override
  String get errorRideOwn =>
      'உங்கள் சொந்தக் காரில் இருக்கையை முன்பதிவு செய்ய முடியாது.';

  @override
  String get errorRideBarred =>
      'இப்போது நீங்கள் பகிர்வு கார்களை முன்பதிவு செய்ய முடியாது. எங்கள் குழுவின் செய்தியைப் பாருங்கள்.';

  @override
  String get errorRidePrice =>
      'இந்தப் பயணத்தின் விலை வேறு. பயணத்தை மீண்டும் பார்க்கவும்.';

  @override
  String get errorRideSold =>
      'பயணிகள் ஏற்கனவே இதைவிட அதிக இருக்கைகளை முன்பதிவு செய்துள்ளனர்.';

  @override
  String get errorRideKept =>
      'பயணிகள் இந்தப் பயணத்தைக் கேட்டுள்ளனர், எனவே இது மாறாது.';

  @override
  String get errorRidePaid =>
      'ஒருவர் இப்போதுதான் இருக்கைக்குப் பணம் செலுத்தினார். ரத்து செய்வதற்கு முன் பயணத்தை மீண்டும் பார்க்கவும்.';

  @override
  String get refundOwner => 'பயணம் ரத்து செய்யப்பட்டது';

  @override
  String get rideRefundShow => 'பணம் திரும்பும் நிலையைப் பார்க்கவும்';

  @override
  String get rideEarnTitle => 'என் காரின் வருமானம்';

  @override
  String get rideEarnComing => 'வரவுள்ள பயணங்கள்';

  @override
  String get rideEarnDone => 'முடிந்த பயணங்கள்';

  @override
  String get rideEarnTrips => 'பயணங்கள்';

  @override
  String get rideEarnNone => 'இன்னும் யாரும் இருக்கைக்குப் பணம் செலுத்தவில்லை.';

  @override
  String rideEarnLine(String seats, String fares, String commission) {
    return 'பணம் செலுத்திய இருக்கைகள்: $seats. $fares, தரகு $commission கழித்து';
  }

  @override
  String get rideEarnApart =>
      'கார் பகிர்வுப் பணம் வேன் முன்பதிவுகளிலிருந்து தனியாக வைக்கப்படுகிறது.';

  @override
  String get rideEarnAll => 'எல்லாக் கொடுப்பனவுகளையும் பார்';

  @override
  String get rideRun => 'உங்கள் பயணம்';

  @override
  String get rideRunHelp =>
      'யார் ஏறுகிறார்கள் என்பதைக் குறியுங்கள். பிறகு பயணத்தைத் தொடங்குங்கள். நீங்கள் முடித்த பயணத்திற்கு மட்டுமே பணம் கிடைக்கும்.';

  @override
  String get rideBoard => 'ஏறிவிட்டார்';

  @override
  String rideBoardWho(String name) {
    return '$name ஏறிவிட்டார்';
  }

  @override
  String get rideTravelled => 'பயணித்தார்';

  @override
  String get rideAbsentHelp =>
      'அனைவரும் வந்திருந்தால் யாரையும் குறிக்க வேண்டாம். வராதவருக்குப் பணம் திரும்பக் கிடைக்காது.';

  @override
  String get rideStartSure =>
      'இப்போது பயணத்தைத் தொடங்கவா? அதன் பிறகு யாரும் முன்பதிவு செய்யவோ ரத்து செய்யவோ முடியாது.';

  @override
  String get rideDone => 'பயணம் முடிந்தது';

  @override
  String get rideToFinish => 'இந்தப் பயணத்தை முடிக்கவும்';

  @override
  String get errorTicketUsed =>
      'இந்தப் பயணச்சீட்டு ஏற்கனவே சரிபார்க்கப்பட்டது.';

  @override
  String get errorTicketWrong => 'இது இந்தப் பயணத்திற்கான பயணச்சீட்டு அல்ல.';

  @override
  String get errorTicketCancelled => 'இந்த முன்பதிவு ரத்து செய்யப்பட்டது.';

  @override
  String get errorBoarding =>
      'புறப்படுவதற்கு ஒரு மணி நேரத்திற்கு முன்பிருந்து பயணம் முடியும் வரை பயணச்சீட்டுகளைச் சரிபார்க்கலாம்.';

  @override
  String get rideUndo => 'ஏறவில்லை என மாற்று';

  @override
  String get rideCamera =>
      'கேமராவைப் பயன்படுத்த முடியவில்லை. தொலைபேசி அமைப்புகளில் அனுமதியுங்கள், அல்லது பயணியைப் பெயரால் குறியுங்கள்.';

  @override
  String get rideTrackShow => 'காரைப் பின்தொடரவும்';

  @override
  String get rideTrackTitle => 'உங்கள் கார் வருகிறது';

  @override
  String get rideTrackWaiting =>
      'பயணம் இன்னும் தொடங்கவில்லை. உரிமையாளர் தொடங்கியதும் கார் இங்கே தெரியும்.';

  @override
  String get rideTrackNoPlace =>
      'பயணம் தொடங்கிவிட்டது. காரின் இருப்பிடத்திற்காகக் காத்திருக்கிறோம்.';

  @override
  String rideTrackLeft(String km) {
    return 'இன்னும் சுமார் $km கி.மீ.';
  }

  @override
  String get rideTrackOnly =>
      'இந்தப் பயணம் நடக்கும்போது மட்டுமே காரைப் பார்க்கலாம். நேரம் ஒரு மதிப்பீடு, கோடு சரியான சாலை அல்ல.';

  @override
  String get rideShareHelp =>
      'இணைப்பு உள்ளவர்கள் பயணம் முடியும் வரை காரையும் வழியையும் உங்கள் முதல் பெயரையும் பார்ப்பார்கள். உங்கள் தொலைபேசி, கட்டணம் தெரியாது.';

  @override
  String rideFollowTitle(String name, String place) {
    return '$name $place நோக்கிப் பயணிக்கிறார்';
  }

  @override
  String get rideFollowOnly =>
      'பயணம் முடிந்ததும் அல்லது இணைப்பு நிறுத்தப்பட்டதும் இந்தப் பக்கம் மூடப்படும். நேரம் ஒரு மதிப்பீடு, கோடு சரியான சாலை அல்ல.';

  @override
  String get rideNextStop => 'அடுத்த நிறுத்தம்';

  @override
  String get rideKmLeft => 'மீதமுள்ள தூரம்';

  @override
  String rideKm(String km) {
    return 'சுமார் $km கி.மீ.';
  }

  @override
  String get rideArrives => 'வந்து சேரும் நேரம், சுமார்';

  @override
  String get rideOnlyDuring =>
      'இந்தப் பயணத்தின் தொடக்கம் முதல் முடிவு வரை மட்டுமே உங்கள் இருப்பிடம் பகிரப்படும்.';

  @override
  String get rideSeen => 'பயணிகள் உங்களைப் பார்க்கலாம்';

  @override
  String get rideUnseen =>
      'உங்கள் பயணிகளால் இன்னும் காரைப் பார்க்க முடியாது. பயணத்தின்போது Android செயலி உங்கள் இருப்பிடத்தை அனுப்பும்.';

  @override
  String get rideGpsWhy => 'கார் எங்கே என்று உங்கள் பயணிகள் பார்ப்பார்கள்.';

  @override
  String get rideGpsOff => 'உங்கள் பயணிகளால் காரைப் பார்க்க முடியாது.';

  @override
  String get safeTitle => 'பாதுகாப்பு';

  @override
  String get safeContactHelp =>
      'அவசர பொத்தானை அழுத்தும்போது, உங்கள் பயணத்தின் இணைப்புடன் இவருக்கு SMS செல்லும்.';

  @override
  String get safeContactNone =>
      'இன்னும் யாரும் இல்லை. நீங்கள் நம்பும் ஒருவரைச் சேர்க்கவும்.';

  @override
  String get safeContactSaved => 'சேமிக்கப்பட்டது';

  @override
  String get safeReport => 'புகார் அல்லது தடை';

  @override
  String get safeUnsafe => 'ஆபத்தான ஓட்டுதல்';

  @override
  String get safeRude => 'மரியாதையின்மை அல்லது மிரட்டல்';

  @override
  String get safeCar => 'வேறு கார் அல்லது ஓட்டுநர்';

  @override
  String get safeMoney => 'கூடுதல் பணம் கேட்டார்';

  @override
  String get safeBlock =>
      'இவரைத் தடுக்கவும். ஒருவர் பயணத்தை மற்றவர் பார்க்க முடியாது.';

  @override
  String get safeBlockPaid => 'பணம் செலுத்திய இருக்கைகள் அப்படியே இருக்கும்.';

  @override
  String get safeSecret => 'யார் புகார் செய்தார் என்பதை இவர் பார்க்க முடியாது.';

  @override
  String get safeSend => 'புகாரை அனுப்பு';

  @override
  String get safeOnlyBlock => 'தடுக்க மட்டும்';

  @override
  String get safeBlocked => 'நீங்கள் தடுத்தவர்கள்';

  @override
  String get safeAllow => 'மீண்டும் அனுமதி';

  @override
  String get safeTeam => 'உங்கள் புகார் எங்கள் குழுவுக்குச் செல்லும்.';

  @override
  String get safeShare => 'என் பயணத்தைப் பகிர்';

  @override
  String get rateTitle => 'உங்கள் பயணம் எப்படி இருந்தது?';

  @override
  String rateStars(String stars) {
    return '5 இல் $stars நட்சத்திரங்கள்';
  }

  @override
  String get rate1 => 'மிக மோசம்';

  @override
  String get rate2 => 'மோசம்';

  @override
  String get rate3 => 'பரவாயில்லை';

  @override
  String get rate4 => 'நல்லது';

  @override
  String get rate5 => 'மிகச் சிறப்பு';

  @override
  String get rateChoose => '1 முதல் 5 நட்சத்திரங்களைத் தேர்ந்தெடுக்கவும்';

  @override
  String get rateMore => 'விரும்பினால் மற்றவர்களுக்கு மேலும் சொல்லுங்கள்';

  @override
  String get rateBoth =>
      'மற்றவரும் உங்களை மதிப்பிடுவார். இருவரும் எழுதிய பின் அல்லது 7 நாட்களுக்குப் பின் இருவரும் மதிப்புரைகளைப் பார்ப்பீர்கள்.';

  @override
  String get rateInstead => 'பதிலாக ஒரு சிக்கலைப் புகாரளிக்கவும்';

  @override
  String get rateSend => 'மதிப்புரையை அனுப்பு';

  @override
  String get rateRide => 'இந்தப் பயணத்தை மதிப்பிடு';

  @override
  String rateUntil(String time) {
    return '$time வரை மதிப்பிடலாம்.';
  }

  @override
  String get rateMine => 'உங்கள் மதிப்புரை';

  @override
  String get rateTheirs => 'மற்றவர் எழுதியது';

  @override
  String get rateTheirsNone =>
      'நீங்கள் பார்க்கக்கூடிய மற்றவரின் மதிப்புரை இல்லை.';

  @override
  String get rateOver =>
      'இப்போது இந்தப் பயணத்தை மதிப்பிட முடியாது. பயணம் முடிந்து 7 நாட்கள் வரை முடியும்.';

  @override
  String get rateWritten => 'இந்தப் பயணத்தை ஏற்கெனவே மதிப்பிட்டுள்ளீர்கள்.';

  @override
  String get rateReviews => 'மதிப்புரைகள்';

  @override
  String rateFrom(String average, String count) {
    return '$average (மதிப்புரைகள்: $count)';
  }

  @override
  String get rateRating => 'மதிப்பீடு';

  @override
  String get rateNone => 'இன்னும் மதிப்புரைகள் இல்லை';

  @override
  String get rateTurn => 'உங்கள் முறை';

  @override
  String rateWho(String name) {
    return '$name ஐ மதிப்பிடு';
  }

  @override
  String get rateYours => 'உங்கள் மதிப்பீடு';

  @override
  String get profileSee => 'உரிமையாளரையும் மதிப்புரைகளையும் பார்க்கவும்';

  @override
  String get profileFinished => 'முடித்த பயணங்கள்';

  @override
  String get profileCancelled => 'உரிமையாளர் ரத்து செய்தவை';

  @override
  String get profileBack => 'காருக்குத் திரும்பு';

  @override
  String get rideOffSale =>
      'இந்தப் பயணத்தின் விற்பனையை நிறுத்தியுள்ளோம். முன்பதிவு செய்த பயணிகளின் இருக்கைகள் மாறாது.';

  @override
  String get rideStopped =>
      'இந்தப் பயணத்தை ரத்து செய்துள்ளோம். பயணிகளுக்கு முழுத் தொகையும் திரும்பக் கிடைக்கும்.';

  @override
  String get rideOffSalePill => 'விற்பனையில் இல்லை';

  @override
  String get msgOwner => 'உரிமையாளரைத் தொடர்புகொள்ளவும்';

  @override
  String get msgPassenger => 'பயணியைத் தொடர்புகொள்ளவும்';

  @override
  String msgCall(String phone) {
    return '$phone ஐ அழைக்கவும்';
  }

  @override
  String get msgHelp =>
      'முன்பதிவு செய்த பிறகும் பயணம் முடியும் வரையும் மட்டுமே ஒருவர் மற்றவரின் தொலைபேசி எண்ணைப் பார்க்க முடியும்.';

  @override
  String get msgNone => 'இன்னும் செய்திகள் இல்லை';

  @override
  String get msgText => 'செய்தி';

  @override
  String get errorMsgClosed => 'இனி நீங்கள் ஒருவருக்கொருவர் எழுத முடியாது.';

  @override
  String get errorMsgMany =>
      'நீங்கள் மிக அதிகமான செய்திகளை எழுதியுள்ளீர்கள். தயவுசெய்து அழைக்கவும்.';

  @override
  String get askPlace => 'வேறு இடம்';

  @override
  String get askPlaceLink => 'வேறு இடத்தைக் கேளுங்கள்';

  @override
  String askPlaceHelp(String km) {
    return 'முன்பதிவு செய்வதற்கு முன், வேறு இடத்தில் நிறுத்தும்படி உரிமையாளரிடம் கேளுங்கள். வழி அதிகபட்சம் $km கி.மீ நீளலாம்.';
  }

  @override
  String get askPlaceOn => 'அங்கே ஏறுவேன்';

  @override
  String get askPlaceOff => 'அங்கே இறங்குவேன்';

  @override
  String get askPlaceSend => 'உரிமையாளரிடம் கேள்';

  @override
  String get askPlaceSent => 'பதிலுக்காகக் காத்திருக்கிறது';

  @override
  String get askPlaceYes => 'கார் அங்கே நிற்கும்';

  @override
  String get askPlaceNo => 'உரிமையாளர் மறுத்தார்';

  @override
  String askPlaceMore(String km, String minutes) {
    return 'சுமார் $km கி.மீ, $minutes நிமிடம் அதிகம்';
  }

  @override
  String get askPlaceUse => 'இந்த இடத்துடன் முன்பதிவு செய்';

  @override
  String get askPlaceOwner => 'பயணிகள் வேறு இடத்தைக் கேட்கிறார்கள்';

  @override
  String askPlaceWhoOn(String name) {
    return '$name இங்கே ஏற விரும்புகிறார்';
  }

  @override
  String askPlaceWhoOff(String name) {
    return '$name இங்கே இறங்க விரும்புகிறார்';
  }

  @override
  String get askPlaceAdd => 'இடத்தைச் சேர்';

  @override
  String get askPlaceTimes => 'மற்ற நிறுத்தங்களின் நேரங்கள் மாறாது.';

  @override
  String get errorPlaceFar =>
      'இந்த இடம் காரின் வழியிலிருந்து அதிக தூரத்தில் உள்ளது.';

  @override
  String get errorPlaceThere => 'கார் ஏற்கனவே அங்கே நிற்கும்.';

  @override
  String get errorPlaceAsked => 'இந்த இடத்தை ஏற்கனவே கேட்டுவிட்டீர்கள்.';

  @override
  String get errorPlaceMany => 'ஒரு பயணத்துக்கு மூன்று இடங்களைக் கேட்கலாம்.';

  @override
  String get errorPlaceAnswered => 'இந்தக் கோரிக்கைக்கு ஏற்கனவே பதில் உள்ளது.';

  @override
  String dashHello(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String get dashNext => 'அடுத்த பயணம்';

  @override
  String get dashNone => 'இன்னும் பயணம் எதுவும் திட்டமிடப்படவில்லை.';

  @override
  String get dashPayout => 'அடுத்த கொடுப்பனவு';

  @override
  String dashPaperEnds(String paper, String day) {
    return '$paper: $day அன்று முடிகிறது. அதற்கு முன் புதியதை அனுப்புங்கள்.';
  }

  @override
  String dashPaperOver(String paper, String day) {
    return '$paper: $day அன்று முடிந்துவிட்டது. புதியதை இப்போதே அனுப்புங்கள்.';
  }

  @override
  String get rideDays => 'கார்கள் உள்ள நாட்கள்';

  @override
  String rideDayCars(String count) {
    return 'கார்கள்: $count';
  }

  @override
  String rideDayFrom(String price) {
    return '$price முதல்';
  }

  @override
  String get rideVia => 'வழியில் நிறுத்தம், தேவைப்பட்டால்';

  @override
  String get rideViaRemove => 'இந்த நிறுத்தம் இல்லாமல்';

  @override
  String get rideBagsNeeded => 'பெரிய பைகள்';
}
