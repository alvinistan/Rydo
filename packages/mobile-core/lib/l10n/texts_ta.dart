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
}
