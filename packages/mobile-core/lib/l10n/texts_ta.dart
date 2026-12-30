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
  String get seatNotSold => 'விற்பனைக்கு இல்லை';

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
  String tripCancelTerms(String hours, String percent) {
    return 'புறப்படுவதற்கு $hours மணி நேரம் முன்பு வரை முழுப் பணமும் திரும்பக் கிடைக்கும். அதன் பின் கட்டணத்தில் $percent%. வேன் புறப்பட்ட பின் பணம் திரும்பக் கிடைக்காது.';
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
  String get whoWoman => 'இந்த இருக்கை ஒரு பெண்ணுக்கானது';

  @override
  String get whoWomanNeeded =>
      'இந்த இருக்கையை ஒரு பெண்ணுக்கு மட்டுமே முன்பதிவு செய்யலாம். பெட்டியைத் தேர்வுசெய்யவும் அல்லது வேறு இருக்கையைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get whoPrivacy =>
      'இந்தப் பயணத்தின் நிறுவனமும் ஓட்டுநரும் மட்டுமே பெயர்களையும் எண்களையும் பார்ப்பார்கள்.';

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
}
