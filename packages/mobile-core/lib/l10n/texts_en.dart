// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class TextsEn extends Texts {
  TextsEn([String locale = 'en']) : super(locale);

  @override
  String get appPassenger => 'Passenger';

  @override
  String get appOwner => 'Owner';

  @override
  String get appAdmin => 'Admin';

  @override
  String get appDriver => 'Driver';

  @override
  String get language => 'Language';

  @override
  String get navigation => 'Main menu';

  @override
  String get skipToContent => 'Skip to content';

  @override
  String get home => 'Home';

  @override
  String get passengerWelcome =>
      'Share a seat, take a daily van or hire a whole van';

  @override
  String get ownerWelcome => 'Manage your vehicles, drivers and trips';

  @override
  String get adminWelcome => 'Run the marketplace';

  @override
  String get driverWelcome => 'Your trips and passengers';

  @override
  String get comingSoon =>
      'This service is being built. Features appear here as they become ready.';

  @override
  String get serviceStatus => 'Service status';

  @override
  String get statusChecking => 'Checking the connection';

  @override
  String get statusOnline => 'Connected';

  @override
  String get statusOffline =>
      'Cannot reach the service. Check your internet connection and try again.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get loading => 'Loading';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorBody =>
      'Please try again. If it keeps happening, contact support.';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get notFoundBody =>
      'The page may have moved or the link may be wrong.';

  @override
  String get goHome => 'Go to the home page';

  @override
  String get signIn => 'Sign in';

  @override
  String get signInOrRegister => 'Sign in or register';

  @override
  String get signOut => 'Sign out';

  @override
  String get phoneTitle => 'What is your mobile number?';

  @override
  String get phoneHelp =>
      'We will send a 6-digit code by SMS. New numbers get an account automatically.';

  @override
  String get phoneNumber => 'Mobile number';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentTo(String phone) {
    return 'Sent to $phone';
  }

  @override
  String get changeNumber => 'Change number';

  @override
  String get codeLabel => '6-digit code';

  @override
  String codeWait(String seconds) {
    return 'You can ask for a new code in $seconds seconds.';
  }

  @override
  String get codeAgain => 'Send a new code';

  @override
  String get confirm => 'Confirm';

  @override
  String get errorPhone =>
      'Enter a Sri Lankan mobile number, for example 077 123 4567.';

  @override
  String get errorCode => 'The code is wrong or too old.';

  @override
  String get errorTooMany => 'Too many attempts. Please wait and try again.';

  @override
  String get errorSms =>
      'SMS messages cannot be sent now. Please try again later.';

  @override
  String get errorSuspended =>
      'This account is suspended. Please contact support.';

  @override
  String get errorConnection => 'Cannot reach the service. Please try again.';

  @override
  String get account => 'My account';

  @override
  String get accountName => 'Your name';

  @override
  String get accountLanguage => 'Language for messages';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get errorName => 'Enter your name.';

  @override
  String get checkDraft => 'Not sent yet';

  @override
  String get checkPending => 'Being checked';

  @override
  String get checkMoreInfo => 'Please correct';

  @override
  String get checkVerified => 'Verified';

  @override
  String get checkRejected => 'Not accepted';

  @override
  String get checkSuspended => 'Suspended';

  @override
  String get paperNeeded => 'Needed';

  @override
  String get paperReceived => 'Received';

  @override
  String get paperAccepted => 'Approved';

  @override
  String get paperRejected => 'Send again';

  @override
  String get paperExpired => 'Ended';

  @override
  String get paperUpload => 'Upload';

  @override
  String get paperReplace => 'Send a new one';

  @override
  String paperEnds(String date) {
    return 'Ends $date';
  }

  @override
  String get paperEndDate => 'Date on which it ends';

  @override
  String get docLicenceFront => 'Driving licence, front';

  @override
  String get docLicenceBack => 'Driving licence, back';

  @override
  String get docPhoto => 'Your photo';

  @override
  String get docOther => 'Other paper';

  @override
  String get sendForCheck => 'Send for checking';

  @override
  String get fullName => 'Full name';

  @override
  String get licenceNumber => 'Driving licence number';

  @override
  String driverAdded(String company) {
    return '$company added you';
  }

  @override
  String get driverNoCompany => 'No company has added this number yet';

  @override
  String get driverNoCompanyHelp =>
      'Ask your company to add your mobile number. Then come back here.';

  @override
  String get driverJoinNote =>
      'This is your own login. Fares are paid to the company, so you do not need a bank account here.';

  @override
  String get driverPapers => 'Your papers';

  @override
  String get driverJoin => 'Join';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get choosePhoto => 'Choose a photo';

  @override
  String get driverChecking =>
      'We are checking your papers. You can drive when they are approved.';

  @override
  String get driverReady => 'Your papers are approved.';

  @override
  String get daysOff => 'Days off';

  @override
  String get daysOffNone => 'None planned';

  @override
  String get errorFullName => 'Enter the full name.';

  @override
  String get errorLicence => 'Enter the number as printed on the licence.';

  @override
  String get errorLicenceUsed =>
      'Another driver uses this licence number. Please check it.';

  @override
  String get errorEndDate => 'Enter a date that is still to come.';

  @override
  String get errorFileType => 'Send a JPEG or PNG picture, or a PDF.';

  @override
  String get errorFileLarge => 'The file is too large. 10 MB is the limit.';

  @override
  String get errorPapersMissing => 'Some papers are still missing.';

  @override
  String get errorLocked =>
      'These details are being checked or approved. Contact support to change them.';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get placeFind => 'Type a town or place';

  @override
  String get placeNoneFound => 'No place found';
}
