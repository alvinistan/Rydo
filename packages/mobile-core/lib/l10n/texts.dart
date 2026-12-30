import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'texts_en.dart';
import 'texts_si.dart';
import 'texts_ta.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of Texts
/// returned by `Texts.of(context)`.
///
/// Applications need to include `Texts.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/texts.dart';
///
/// return MaterialApp(
///   localizationsDelegates: Texts.localizationsDelegates,
///   supportedLocales: Texts.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the Texts.supportedLocales
/// property.
abstract class Texts {
  Texts(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static Texts of(BuildContext context) {
    return Localizations.of<Texts>(context, Texts)!;
  }

  static const LocalizationsDelegate<Texts> delegate = _TextsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('si'),
    Locale('ta'),
  ];

  /// No description provided for @appPassenger.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get appPassenger;

  /// No description provided for @appOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get appOwner;

  /// No description provided for @appAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get appAdmin;

  /// No description provided for @appDriver.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get appDriver;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @navigation.
  ///
  /// In en, this message translates to:
  /// **'Main menu'**
  String get navigation;

  /// No description provided for @skipToContent.
  ///
  /// In en, this message translates to:
  /// **'Skip to content'**
  String get skipToContent;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @passengerWelcome.
  ///
  /// In en, this message translates to:
  /// **'Share a seat, take a daily van or hire a whole van'**
  String get passengerWelcome;

  /// No description provided for @ownerWelcome.
  ///
  /// In en, this message translates to:
  /// **'Manage your vehicles, drivers and trips'**
  String get ownerWelcome;

  /// No description provided for @adminWelcome.
  ///
  /// In en, this message translates to:
  /// **'Run the marketplace'**
  String get adminWelcome;

  /// No description provided for @driverWelcome.
  ///
  /// In en, this message translates to:
  /// **'Your trips and passengers'**
  String get driverWelcome;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'This service is being built. Features appear here as they become ready.'**
  String get comingSoon;

  /// No description provided for @serviceStatus.
  ///
  /// In en, this message translates to:
  /// **'Service status'**
  String get serviceStatus;

  /// No description provided for @statusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the connection'**
  String get statusChecking;

  /// No description provided for @statusOnline.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get statusOnline;

  /// No description provided for @statusOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the service. Check your internet connection and try again.'**
  String get statusOffline;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @errorBody.
  ///
  /// In en, this message translates to:
  /// **'Please try again. If it keeps happening, contact support.'**
  String get errorBody;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFoundTitle;

  /// No description provided for @notFoundBody.
  ///
  /// In en, this message translates to:
  /// **'The page may have moved or the link may be wrong.'**
  String get notFoundBody;

  /// No description provided for @goHome.
  ///
  /// In en, this message translates to:
  /// **'Go to the home page'**
  String get goHome;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signInOrRegister.
  ///
  /// In en, this message translates to:
  /// **'Sign in or register'**
  String get signInOrRegister;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @phoneTitle.
  ///
  /// In en, this message translates to:
  /// **'What is your mobile number?'**
  String get phoneTitle;

  /// No description provided for @phoneHelp.
  ///
  /// In en, this message translates to:
  /// **'We will send a 6-digit code by SMS. New numbers get an account automatically.'**
  String get phoneHelp;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get phoneNumber;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent to {phone}'**
  String codeSentTo(String phone);

  /// No description provided for @changeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get changeNumber;

  /// No description provided for @codeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeLabel;

  /// No description provided for @codeWait.
  ///
  /// In en, this message translates to:
  /// **'You can ask for a new code in {seconds} seconds.'**
  String codeWait(String seconds);

  /// No description provided for @codeAgain.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get codeAgain;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @errorPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter a Sri Lankan mobile number, for example 077 123 4567.'**
  String get errorPhone;

  /// No description provided for @errorCode.
  ///
  /// In en, this message translates to:
  /// **'The code is wrong or too old.'**
  String get errorCode;

  /// No description provided for @errorTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait and try again.'**
  String get errorTooMany;

  /// No description provided for @errorSms.
  ///
  /// In en, this message translates to:
  /// **'SMS messages cannot be sent now. Please try again later.'**
  String get errorSms;

  /// No description provided for @errorSuspended.
  ///
  /// In en, this message translates to:
  /// **'This account is suspended. Please contact support.'**
  String get errorSuspended;

  /// No description provided for @errorConnection.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the service. Please try again.'**
  String get errorConnection;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get account;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get accountName;

  /// No description provided for @accountLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language for messages'**
  String get accountLanguage;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @errorName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get errorName;

  /// No description provided for @checkDraft.
  ///
  /// In en, this message translates to:
  /// **'Not sent yet'**
  String get checkDraft;

  /// No description provided for @checkPending.
  ///
  /// In en, this message translates to:
  /// **'Being checked'**
  String get checkPending;

  /// No description provided for @checkMoreInfo.
  ///
  /// In en, this message translates to:
  /// **'Please correct'**
  String get checkMoreInfo;

  /// No description provided for @checkVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get checkVerified;

  /// No description provided for @checkRejected.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get checkRejected;

  /// No description provided for @checkSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get checkSuspended;

  /// No description provided for @paperNeeded.
  ///
  /// In en, this message translates to:
  /// **'Needed'**
  String get paperNeeded;

  /// No description provided for @paperReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get paperReceived;

  /// No description provided for @paperAccepted.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get paperAccepted;

  /// No description provided for @paperRejected.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get paperRejected;

  /// No description provided for @paperExpired.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get paperExpired;

  /// No description provided for @paperUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get paperUpload;

  /// No description provided for @paperReplace.
  ///
  /// In en, this message translates to:
  /// **'Send a new one'**
  String get paperReplace;

  /// No description provided for @paperEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String paperEnds(String date);

  /// No description provided for @paperEndDate.
  ///
  /// In en, this message translates to:
  /// **'Date on which it ends'**
  String get paperEndDate;

  /// No description provided for @docLicenceFront.
  ///
  /// In en, this message translates to:
  /// **'Driving licence, front'**
  String get docLicenceFront;

  /// No description provided for @docLicenceBack.
  ///
  /// In en, this message translates to:
  /// **'Driving licence, back'**
  String get docLicenceBack;

  /// No description provided for @docPhoto.
  ///
  /// In en, this message translates to:
  /// **'Your photo'**
  String get docPhoto;

  /// No description provided for @docOther.
  ///
  /// In en, this message translates to:
  /// **'Other paper'**
  String get docOther;

  /// No description provided for @sendForCheck.
  ///
  /// In en, this message translates to:
  /// **'Send for checking'**
  String get sendForCheck;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @licenceNumber.
  ///
  /// In en, this message translates to:
  /// **'Driving licence number'**
  String get licenceNumber;

  /// No description provided for @driverAdded.
  ///
  /// In en, this message translates to:
  /// **'{company} added you'**
  String driverAdded(String company);

  /// No description provided for @driverNoCompany.
  ///
  /// In en, this message translates to:
  /// **'No company has added this number yet'**
  String get driverNoCompany;

  /// No description provided for @driverNoCompanyHelp.
  ///
  /// In en, this message translates to:
  /// **'Ask your company to add your mobile number. Then come back here.'**
  String get driverNoCompanyHelp;

  /// No description provided for @driverJoinNote.
  ///
  /// In en, this message translates to:
  /// **'This is your own login. Fares are paid to the company, so you do not need a bank account here.'**
  String get driverJoinNote;

  /// No description provided for @driverPapers.
  ///
  /// In en, this message translates to:
  /// **'Your papers'**
  String get driverPapers;

  /// No description provided for @driverJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get driverJoin;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get choosePhoto;

  /// No description provided for @driverChecking.
  ///
  /// In en, this message translates to:
  /// **'We are checking your papers. You can drive when they are approved.'**
  String get driverChecking;

  /// No description provided for @driverReady.
  ///
  /// In en, this message translates to:
  /// **'Your papers are approved.'**
  String get driverReady;

  /// No description provided for @daysOff.
  ///
  /// In en, this message translates to:
  /// **'Days off'**
  String get daysOff;

  /// No description provided for @daysOffNone.
  ///
  /// In en, this message translates to:
  /// **'None planned'**
  String get daysOffNone;

  /// No description provided for @errorFullName.
  ///
  /// In en, this message translates to:
  /// **'Enter the full name.'**
  String get errorFullName;

  /// No description provided for @errorLicence.
  ///
  /// In en, this message translates to:
  /// **'Enter the number as printed on the licence.'**
  String get errorLicence;

  /// No description provided for @errorLicenceUsed.
  ///
  /// In en, this message translates to:
  /// **'Another driver uses this licence number. Please check it.'**
  String get errorLicenceUsed;

  /// No description provided for @errorEndDate.
  ///
  /// In en, this message translates to:
  /// **'Enter a date that is still to come.'**
  String get errorEndDate;

  /// No description provided for @errorFileType.
  ///
  /// In en, this message translates to:
  /// **'Send a JPEG or PNG picture, or a PDF.'**
  String get errorFileType;

  /// No description provided for @errorFileLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large. 10 MB is the limit.'**
  String get errorFileLarge;

  /// No description provided for @errorPapersMissing.
  ///
  /// In en, this message translates to:
  /// **'Some papers are still missing.'**
  String get errorPapersMissing;

  /// No description provided for @errorLocked.
  ///
  /// In en, this message translates to:
  /// **'These details are being checked or approved. Contact support to change them.'**
  String get errorLocked;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @placeFind.
  ///
  /// In en, this message translates to:
  /// **'Type a town or place'**
  String get placeFind;

  /// No description provided for @placeNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No place found'**
  String get placeNoneFound;
}

class _TextsDelegate extends LocalizationsDelegate<Texts> {
  const _TextsDelegate();

  @override
  Future<Texts> load(Locale locale) {
    return SynchronousFuture<Texts>(lookupTexts(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'si', 'ta'].contains(locale.languageCode);

  @override
  bool shouldReload(_TextsDelegate old) => false;
}

Texts lookupTexts(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return TextsEn();
    case 'si':
      return TextsSi();
    case 'ta':
      return TextsTa();
  }

  throw FlutterError(
    'Texts.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
