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
}
