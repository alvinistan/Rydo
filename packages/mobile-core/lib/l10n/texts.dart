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

  /// No description provided for @fileOpen.
  ///
  /// In en, this message translates to:
  /// **'Open full size'**
  String get fileOpen;

  /// No description provided for @fileFailed.
  ///
  /// In en, this message translates to:
  /// **'The file cannot be shown.'**
  String get fileFailed;

  /// No description provided for @ownDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get ownDashboard;

  /// No description provided for @ownRegistration.
  ///
  /// In en, this message translates to:
  /// **'My registration'**
  String get ownRegistration;

  /// No description provided for @ownBank.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get ownBank;

  /// No description provided for @ownVehicles.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get ownVehicles;

  /// No description provided for @ownDrivers.
  ///
  /// In en, this message translates to:
  /// **'Drivers'**
  String get ownDrivers;

  /// No description provided for @ownHello.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String ownHello(String name);

  /// No description provided for @ownTodo.
  ///
  /// In en, this message translates to:
  /// **'Needs you today'**
  String get ownTodo;

  /// No description provided for @ownTodoNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting for you.'**
  String get ownTodoNone;

  /// No description provided for @ownTodoStart.
  ///
  /// In en, this message translates to:
  /// **'Register your company or van'**
  String get ownTodoStart;

  /// No description provided for @ownTodoCompany.
  ///
  /// In en, this message translates to:
  /// **'Complete your registration'**
  String get ownTodoCompany;

  /// No description provided for @ownTodoBank.
  ///
  /// In en, this message translates to:
  /// **'Add a bank account for your earnings'**
  String get ownTodoBank;

  /// No description provided for @ownTodoFirstVehicle.
  ///
  /// In en, this message translates to:
  /// **'Add your first vehicle'**
  String get ownTodoFirstVehicle;

  /// No description provided for @ownTodoVehicle.
  ///
  /// In en, this message translates to:
  /// **'{vehicle}: complete it and send it for checking'**
  String ownTodoVehicle(String vehicle);

  /// No description provided for @ownTodoPaper.
  ///
  /// In en, this message translates to:
  /// **'{vehicle}: {paper} ends on {date}'**
  String ownTodoPaper(String vehicle, String paper, String date);

  /// No description provided for @ownTodoDriver.
  ///
  /// In en, this message translates to:
  /// **'{vehicle} has no driver'**
  String ownTodoDriver(String vehicle);

  /// No description provided for @ownOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get ownOpen;

  /// No description provided for @ownTripsLater.
  ///
  /// In en, this message translates to:
  /// **'Trips and bookings appear here when they are ready.'**
  String get ownTripsLater;

  /// No description provided for @ownRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'Register your company or van'**
  String get ownRegisterTitle;

  /// No description provided for @ownDetails.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get ownDetails;

  /// No description provided for @ownWho.
  ///
  /// In en, this message translates to:
  /// **'Who owns the vehicles?'**
  String get ownWho;

  /// No description provided for @ownPrivate.
  ///
  /// In en, this message translates to:
  /// **'I do, as a person'**
  String get ownPrivate;

  /// No description provided for @ownBusiness.
  ///
  /// In en, this message translates to:
  /// **'A registered business'**
  String get ownBusiness;

  /// No description provided for @ownNameHint.
  ///
  /// In en, this message translates to:
  /// **'Full name as on the identity card'**
  String get ownNameHint;

  /// No description provided for @ownBusinessName.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get ownBusinessName;

  /// No description provided for @ownBusinessNumber.
  ///
  /// In en, this message translates to:
  /// **'Business registration number'**
  String get ownBusinessNumber;

  /// No description provided for @ownIdentityNumber.
  ///
  /// In en, this message translates to:
  /// **'Identity card number'**
  String get ownIdentityNumber;

  /// No description provided for @ownAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get ownAddress;

  /// No description provided for @ownTown.
  ///
  /// In en, this message translates to:
  /// **'Town'**
  String get ownTown;

  /// No description provided for @ownPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get ownPhone;

  /// No description provided for @ownPapers.
  ///
  /// In en, this message translates to:
  /// **'Papers we need'**
  String get ownPapers;

  /// No description provided for @docIdentityFront.
  ///
  /// In en, this message translates to:
  /// **'Identity card, front'**
  String get docIdentityFront;

  /// No description provided for @docIdentityBack.
  ///
  /// In en, this message translates to:
  /// **'Identity card, back'**
  String get docIdentityBack;

  /// No description provided for @docBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business registration'**
  String get docBusiness;

  /// No description provided for @docAddress.
  ///
  /// In en, this message translates to:
  /// **'Proof of address, not older than 3 months'**
  String get docAddress;

  /// No description provided for @docBankProof.
  ///
  /// In en, this message translates to:
  /// **'Bank book or statement'**
  String get docBankProof;

  /// No description provided for @ownOneAccount.
  ///
  /// In en, this message translates to:
  /// **'One company account'**
  String get ownOneAccount;

  /// No description provided for @ownOneAccountHelp.
  ///
  /// In en, this message translates to:
  /// **'Add as many vans as you have. Each van gets its own driver, login and schedule. All earnings go to one company bank account.'**
  String get ownOneAccountHelp;

  /// No description provided for @ownChecking.
  ///
  /// In en, this message translates to:
  /// **'We are checking your registration. You can add vans and drivers meanwhile.'**
  String get ownChecking;

  /// No description provided for @ownFromUs.
  ///
  /// In en, this message translates to:
  /// **'Message from us'**
  String get ownFromUs;

  /// No description provided for @ownBankTitle.
  ///
  /// In en, this message translates to:
  /// **'Where we send your earnings'**
  String get ownBankTitle;

  /// No description provided for @ownBankName.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get ownBankName;

  /// No description provided for @ownBankChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose the bank'**
  String get ownBankChoose;

  /// No description provided for @ownBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get ownBranch;

  /// No description provided for @ownBranchCode.
  ///
  /// In en, this message translates to:
  /// **'Branch code, 3 digits'**
  String get ownBranchCode;

  /// No description provided for @ownAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get ownAccountNumber;

  /// No description provided for @ownHolder.
  ///
  /// In en, this message translates to:
  /// **'Name on the account'**
  String get ownHolder;

  /// No description provided for @ownHolderHint.
  ///
  /// In en, this message translates to:
  /// **'The account must be in your name or your company name.'**
  String get ownHolderHint;

  /// No description provided for @ownPayouts.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get ownPayouts;

  /// No description provided for @ownPayoutsHelp.
  ///
  /// In en, this message translates to:
  /// **'No money is sent to an account that is not approved. Payouts start together with trips.'**
  String get ownPayoutsHelp;

  /// No description provided for @ownBankChange.
  ///
  /// In en, this message translates to:
  /// **'If you change it later'**
  String get ownBankChange;

  /// No description provided for @ownBankChangeHelp.
  ///
  /// In en, this message translates to:
  /// **'We send you an SMS and check the new account first. Until then, payouts go to the old one.'**
  String get ownBankChangeHelp;

  /// No description provided for @ownBankEnding.
  ///
  /// In en, this message translates to:
  /// **'{bank}, ending {digits}'**
  String ownBankEnding(String bank, String digits);

  /// No description provided for @ownVehicleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a vehicle'**
  String get ownVehicleAdd;

  /// No description provided for @ownVehicleNone.
  ///
  /// In en, this message translates to:
  /// **'No vehicles yet.'**
  String get ownVehicleNone;

  /// No description provided for @ownSeatsVerified.
  ///
  /// In en, this message translates to:
  /// **'{count} verified seats'**
  String ownSeatsVerified(String count);

  /// No description provided for @ownSeatsNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Seats not verified yet'**
  String get ownSeatsNotVerified;

  /// No description provided for @ownDriverIs.
  ///
  /// In en, this message translates to:
  /// **'Driver: {name}'**
  String ownDriverIs(String name);

  /// No description provided for @ownNoDriver.
  ///
  /// In en, this message translates to:
  /// **'No driver yet'**
  String get ownNoDriver;

  /// No description provided for @ownBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get ownBrand;

  /// No description provided for @ownModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get ownModel;

  /// No description provided for @ownVariant.
  ///
  /// In en, this message translates to:
  /// **'Model code'**
  String get ownVariant;

  /// No description provided for @ownChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get ownChoose;

  /// No description provided for @ownYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get ownYear;

  /// No description provided for @ownPlate.
  ///
  /// In en, this message translates to:
  /// **'Registration number'**
  String get ownPlate;

  /// No description provided for @ownSeats.
  ///
  /// In en, this message translates to:
  /// **'Passenger seats on the registration'**
  String get ownSeats;

  /// No description provided for @ownSeatsHint.
  ///
  /// In en, this message translates to:
  /// **'Do not count the driver. The model does not tell us the seats, so we read them from your registration.'**
  String get ownSeatsHint;

  /// No description provided for @ownAc.
  ///
  /// In en, this message translates to:
  /// **'Air conditioned'**
  String get ownAc;

  /// No description provided for @ownLuggage.
  ///
  /// In en, this message translates to:
  /// **'Large bags that fit'**
  String get ownLuggage;

  /// No description provided for @ownColour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get ownColour;

  /// No description provided for @ownFeatures.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get ownFeatures;

  /// No description provided for @ownEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get ownEdit;

  /// No description provided for @ownCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get ownCancel;

  /// No description provided for @ownVehicleDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get ownVehicleDetails;

  /// No description provided for @ownWhoDrives.
  ///
  /// In en, this message translates to:
  /// **'Who drives this van?'**
  String get ownWhoDrives;

  /// No description provided for @ownMainDriver.
  ///
  /// In en, this message translates to:
  /// **'Main driver since {date}'**
  String ownMainDriver(String date);

  /// No description provided for @ownBackupDriver.
  ///
  /// In en, this message translates to:
  /// **'Backup driver since {date}'**
  String ownBackupDriver(String date);

  /// No description provided for @ownFromDate.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String ownFromDate(String date);

  /// No description provided for @ownEarlierDrivers.
  ///
  /// In en, this message translates to:
  /// **'Earlier drivers'**
  String get ownEarlierDrivers;

  /// No description provided for @ownDates.
  ///
  /// In en, this message translates to:
  /// **'{from} to {until}'**
  String ownDates(String from, String until);

  /// No description provided for @ownDriver.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get ownDriver;

  /// No description provided for @ownFirstDay.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get ownFirstDay;

  /// No description provided for @ownSetMain.
  ///
  /// In en, this message translates to:
  /// **'Make main driver'**
  String get ownSetMain;

  /// No description provided for @ownSetBackup.
  ///
  /// In en, this message translates to:
  /// **'Add as backup driver'**
  String get ownSetBackup;

  /// No description provided for @ownEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get ownEnd;

  /// No description provided for @ownAddDriverFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a driver first.'**
  String get ownAddDriverFirst;

  /// No description provided for @ownVehiclePapers.
  ///
  /// In en, this message translates to:
  /// **'Papers'**
  String get ownVehiclePapers;

  /// No description provided for @docRegistration.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get docRegistration;

  /// No description provided for @docInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get docInsurance;

  /// No description provided for @docRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue licence'**
  String get docRevenue;

  /// No description provided for @docFitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness certificate'**
  String get docFitness;

  /// No description provided for @docPermit.
  ///
  /// In en, this message translates to:
  /// **'Passenger permit'**
  String get docPermit;

  /// No description provided for @ownPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get ownPhotos;

  /// No description provided for @viewFront.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get viewFront;

  /// No description provided for @viewBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get viewBack;

  /// No description provided for @viewLeft.
  ///
  /// In en, this message translates to:
  /// **'Left side'**
  String get viewLeft;

  /// No description provided for @viewRight.
  ///
  /// In en, this message translates to:
  /// **'Right side'**
  String get viewRight;

  /// No description provided for @viewInsideFront.
  ///
  /// In en, this message translates to:
  /// **'Inside, front'**
  String get viewInsideFront;

  /// No description provided for @viewInsideSeats.
  ///
  /// In en, this message translates to:
  /// **'Inside, seats'**
  String get viewInsideSeats;

  /// No description provided for @ownPassengerSeats.
  ///
  /// In en, this message translates to:
  /// **'Passenger seats'**
  String get ownPassengerSeats;

  /// No description provided for @ownDeclared.
  ///
  /// In en, this message translates to:
  /// **'You declared'**
  String get ownDeclared;

  /// No description provided for @ownOnRegistration.
  ///
  /// In en, this message translates to:
  /// **'On the registration'**
  String get ownOnRegistration;

  /// No description provided for @ownConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed by us'**
  String get ownConfirmed;

  /// No description provided for @ownNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get ownNotYet;

  /// No description provided for @ownSeatLimit.
  ///
  /// In en, this message translates to:
  /// **'You can never sell more than the confirmed number.'**
  String get ownSeatLimit;

  /// No description provided for @ownLayout.
  ///
  /// In en, this message translates to:
  /// **'Seat layout'**
  String get ownLayout;

  /// No description provided for @ownLayoutHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap a seat to change it'**
  String get ownLayoutHelp;

  /// No description provided for @ownLayoutMove.
  ///
  /// In en, this message translates to:
  /// **'Move seats'**
  String get ownLayoutMove;

  /// No description provided for @ownLayoutMoveHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap a seat to take it out, and an empty place to put one in.'**
  String get ownLayoutMoveHelp;

  /// No description provided for @ownLayoutDone.
  ///
  /// In en, this message translates to:
  /// **'Finish moving'**
  String get ownLayoutDone;

  /// No description provided for @seatNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get seatNormal;

  /// No description provided for @seatLadies.
  ///
  /// In en, this message translates to:
  /// **'Ladies'**
  String get seatLadies;

  /// No description provided for @seatClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get seatClosed;

  /// No description provided for @seatDriver.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get seatDriver;

  /// No description provided for @seatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty place, row {row}, place {column}'**
  String seatEmpty(String row, String column);

  /// No description provided for @seatName.
  ///
  /// In en, this message translates to:
  /// **'Seat {label}, {kind}'**
  String seatName(String label, String kind);

  /// No description provided for @ownLayoutSum.
  ///
  /// In en, this message translates to:
  /// **'{count} seats on sale, {ladies} for ladies'**
  String ownLayoutSum(String count, String ladies);

  /// No description provided for @ownLayoutSave.
  ///
  /// In en, this message translates to:
  /// **'Save layout'**
  String get ownLayoutSave;

  /// No description provided for @ownPhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'{count} photos are still missing.'**
  String ownPhotosMissing(String count);

  /// No description provided for @ownInUse.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get ownInUse;

  /// No description provided for @ownNotInUse.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get ownNotInUse;

  /// No description provided for @ownPause.
  ///
  /// In en, this message translates to:
  /// **'Take out of use for now'**
  String get ownPause;

  /// No description provided for @ownUseAgain.
  ///
  /// In en, this message translates to:
  /// **'Use again'**
  String get ownUseAgain;

  /// No description provided for @ownRetire.
  ///
  /// In en, this message translates to:
  /// **'I sold this vehicle'**
  String get ownRetire;

  /// No description provided for @ownRetireSure.
  ///
  /// In en, this message translates to:
  /// **'Remove {vehicle} from your company? Its history is kept.'**
  String ownRetireSure(String vehicle);

  /// No description provided for @ownRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get ownRemove;

  /// No description provided for @ownVehicleChecking.
  ///
  /// In en, this message translates to:
  /// **'We are checking this vehicle. You can publish trips after we confirm the seats.'**
  String get ownVehicleChecking;

  /// No description provided for @ownRenewal.
  ///
  /// In en, this message translates to:
  /// **'New papers are being checked'**
  String get ownRenewal;

  /// No description provided for @ownDriverList.
  ///
  /// In en, this message translates to:
  /// **'One driver account for each van'**
  String get ownDriverList;

  /// No description provided for @ownDriverNone.
  ///
  /// In en, this message translates to:
  /// **'No drivers yet.'**
  String get ownDriverNone;

  /// No description provided for @ownDriverYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String ownDriverYou(String name);

  /// No description provided for @ownVan.
  ///
  /// In en, this message translates to:
  /// **'Van'**
  String get ownVan;

  /// No description provided for @ownLicence.
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get ownLicence;

  /// No description provided for @ownState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get ownState;

  /// No description provided for @ownNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get ownNone;

  /// No description provided for @ownInvited.
  ///
  /// In en, this message translates to:
  /// **'Invited'**
  String get ownInvited;

  /// No description provided for @ownCanDrive.
  ///
  /// In en, this message translates to:
  /// **'Can drive'**
  String get ownCanDrive;

  /// No description provided for @ownCannotDrive.
  ///
  /// In en, this message translates to:
  /// **'Cannot drive yet'**
  String get ownCannotDrive;

  /// No description provided for @ownAway.
  ///
  /// In en, this message translates to:
  /// **'Away'**
  String get ownAway;

  /// No description provided for @ownLeft.
  ///
  /// In en, this message translates to:
  /// **'Left the company'**
  String get ownLeft;

  /// No description provided for @ownDriverAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a driver'**
  String get ownDriverAdd;

  /// No description provided for @ownInvite.
  ///
  /// In en, this message translates to:
  /// **'Send an invitation by SMS'**
  String get ownInvite;

  /// No description provided for @ownInviteHelp.
  ///
  /// In en, this message translates to:
  /// **'The driver signs in on their own phone and sends their licence. Drivers see trips and passengers, not the company’s money.'**
  String get ownInviteHelp;

  /// No description provided for @ownIDrive.
  ///
  /// In en, this message translates to:
  /// **'I drive myself'**
  String get ownIDrive;

  /// No description provided for @ownIDriveHelp.
  ///
  /// In en, this message translates to:
  /// **'Add yourself with your own number and send your licence here.'**
  String get ownIDriveHelp;

  /// No description provided for @ownLeaveAdd.
  ///
  /// In en, this message translates to:
  /// **'Add days off'**
  String get ownLeaveAdd;

  /// No description provided for @ownLeaveFrom.
  ///
  /// In en, this message translates to:
  /// **'First day'**
  String get ownLeaveFrom;

  /// No description provided for @ownLeaveTo.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get ownLeaveTo;

  /// No description provided for @ownDriverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove driver'**
  String get ownDriverRemove;

  /// No description provided for @ownDriverRemoveSure.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}? They can then work for another company.'**
  String ownDriverRemoveSure(String name);

  /// No description provided for @ownManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get ownManage;

  /// No description provided for @errorNeeded.
  ///
  /// In en, this message translates to:
  /// **'Please fill this in.'**
  String get errorNeeded;

  /// No description provided for @errorIdentity.
  ///
  /// In en, this message translates to:
  /// **'Enter 12 digits, or 9 digits and V or X.'**
  String get errorIdentity;

  /// No description provided for @errorDigits.
  ///
  /// In en, this message translates to:
  /// **'Enter only digits.'**
  String get errorDigits;

  /// No description provided for @errorPlate.
  ///
  /// In en, this message translates to:
  /// **'Enter the number as on the plate, for example PA-1234.'**
  String get errorPlate;

  /// No description provided for @errorPlateUsed.
  ///
  /// In en, this message translates to:
  /// **'This vehicle is registered already. If it is yours, contact support.'**
  String get errorPlateUsed;

  /// No description provided for @errorYear.
  ///
  /// In en, this message translates to:
  /// **'Enter a year between 1950 and next year.'**
  String get errorYear;

  /// No description provided for @errorSeats.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to 60.'**
  String get errorSeats;

  /// No description provided for @errorDriverTaken.
  ///
  /// In en, this message translates to:
  /// **'This number is already a driver, here or at another company.'**
  String get errorDriverTaken;

  /// No description provided for @errorDriverBusy.
  ///
  /// In en, this message translates to:
  /// **'This driver is the main driver of another vehicle at that time.'**
  String get errorDriverBusy;

  /// No description provided for @errorDriverUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This driver is suspended or has left.'**
  String get errorDriverUnavailable;

  /// No description provided for @errorDates.
  ///
  /// In en, this message translates to:
  /// **'Check the two dates.'**
  String get errorDates;

  /// No description provided for @errorLeave.
  ///
  /// In en, this message translates to:
  /// **'The driver is away on some of these days already.'**
  String get errorLeave;

  /// No description provided for @errorPicture.
  ///
  /// In en, this message translates to:
  /// **'This picture cannot be read. Try another one.'**
  String get errorPicture;

  /// No description provided for @errorBankWaiting.
  ///
  /// In en, this message translates to:
  /// **'We are still checking your last bank account.'**
  String get errorBankWaiting;

  /// No description provided for @errorCompanySuspended.
  ///
  /// In en, this message translates to:
  /// **'This company is suspended. Please contact support.'**
  String get errorCompanySuspended;

  /// No description provided for @errorManySeats.
  ///
  /// In en, this message translates to:
  /// **'There are more seats than this vehicle may have.'**
  String get errorManySeats;

  /// No description provided for @ownAddVans.
  ///
  /// In en, this message translates to:
  /// **'You are registered to share a car. To offer vans too, edit your details, add your address and send its proof. We then check your registration again.'**
  String get ownAddVans;

  /// No description provided for @shareCar.
  ///
  /// In en, this message translates to:
  /// **'Share your car'**
  String get shareCar;

  /// No description provided for @shareTitle.
  ///
  /// In en, this message translates to:
  /// **'Going that way anyway? Share your car.'**
  String get shareTitle;

  /// No description provided for @shareNeeds.
  ///
  /// In en, this message translates to:
  /// **'What you need'**
  String get shareNeeds;

  /// No description provided for @shareYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get shareYou;

  /// No description provided for @shareNeedsYou.
  ///
  /// In en, this message translates to:
  /// **'Identity card, licence'**
  String get shareNeedsYou;

  /// No description provided for @shareYourCar.
  ///
  /// In en, this message translates to:
  /// **'Your car'**
  String get shareYourCar;

  /// No description provided for @shareNeedsCar.
  ///
  /// In en, this message translates to:
  /// **'Registration, vehicle insurance, revenue licence'**
  String get shareNeedsCar;

  /// No description provided for @shareForPayouts.
  ///
  /// In en, this message translates to:
  /// **'For payouts'**
  String get shareForPayouts;

  /// No description provided for @shareNeedsBank.
  ///
  /// In en, this message translates to:
  /// **'Your own bank account'**
  String get shareNeedsBank;

  /// No description provided for @shareWeCheck.
  ///
  /// In en, this message translates to:
  /// **'We check every person and car. You can publish trips after we approve both.'**
  String get shareWeCheck;

  /// No description provided for @shareSameLogin.
  ///
  /// In en, this message translates to:
  /// **'Use the same login as for van bookings.'**
  String get shareSameLogin;

  /// No description provided for @shareRegister.
  ///
  /// In en, this message translates to:
  /// **'Register as a car owner'**
  String get shareRegister;

  /// No description provided for @shareStep.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 4'**
  String shareStep(String step);

  /// No description provided for @shareAbout.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get shareAbout;

  /// No description provided for @shareLicence.
  ///
  /// In en, this message translates to:
  /// **'Licence and bank'**
  String get shareLicence;

  /// No description provided for @shareFeatures.
  ///
  /// In en, this message translates to:
  /// **'Car features'**
  String get shareFeatures;

  /// No description provided for @shareEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact'**
  String get shareEmergency;

  /// No description provided for @shareEmergencyHint.
  ///
  /// In en, this message translates to:
  /// **'We call this number only in an emergency. Passengers never see it.'**
  String get shareEmergencyHint;

  /// No description provided for @shareIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity card'**
  String get shareIdentity;

  /// No description provided for @shareNextLicence.
  ///
  /// In en, this message translates to:
  /// **'Next: licence and bank'**
  String get shareNextLicence;

  /// No description provided for @shareNextCar.
  ///
  /// In en, this message translates to:
  /// **'Next: your car'**
  String get shareNextCar;

  /// No description provided for @shareNextFeatures.
  ///
  /// In en, this message translates to:
  /// **'Next: features'**
  String get shareNextFeatures;

  /// No description provided for @shareDrivingLicence.
  ///
  /// In en, this message translates to:
  /// **'Driving licence and photo'**
  String get shareDrivingLicence;

  /// No description provided for @sharePhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Passengers see your photo.'**
  String get sharePhotoHint;

  /// No description provided for @shareSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats, with the driver'**
  String get shareSeats;

  /// No description provided for @shareSeatsHint.
  ///
  /// In en, this message translates to:
  /// **'As on the registration certificate.'**
  String get shareSeatsHint;

  /// No description provided for @shareMoreCars.
  ///
  /// In en, this message translates to:
  /// **'You can add more cars later. Each car is checked on its own.'**
  String get shareMoreCars;

  /// No description provided for @shareGears.
  ///
  /// In en, this message translates to:
  /// **'Gears'**
  String get shareGears;

  /// No description provided for @shareAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get shareAutomatic;

  /// No description provided for @shareManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get shareManual;

  /// No description provided for @shareStatus.
  ///
  /// In en, this message translates to:
  /// **'Your registration'**
  String get shareStatus;

  /// No description provided for @shareCarOwner.
  ///
  /// In en, this message translates to:
  /// **'Car owner'**
  String get shareCarOwner;

  /// No description provided for @shareApproved.
  ///
  /// In en, this message translates to:
  /// **'You are approved as a car owner.'**
  String get shareApproved;

  /// No description provided for @shareChecking.
  ///
  /// In en, this message translates to:
  /// **'We are checking your registration. We show the result here.'**
  String get shareChecking;

  /// No description provided for @shareStillNeeded.
  ///
  /// In en, this message translates to:
  /// **'Still needed: {parts}'**
  String shareStillNeeded(String parts);

  /// No description provided for @shareMyCars.
  ///
  /// In en, this message translates to:
  /// **'My cars'**
  String get shareMyCars;

  /// No description provided for @shareAddCar.
  ///
  /// In en, this message translates to:
  /// **'Add a car'**
  String get shareAddCar;

  /// No description provided for @shareCarPapers.
  ///
  /// In en, this message translates to:
  /// **'Papers and photos of the car'**
  String get shareCarPapers;

  /// No description provided for @shareSeatsOffered.
  ///
  /// In en, this message translates to:
  /// **'{count} seats may be offered on a trip'**
  String shareSeatsOffered(String count);

  /// No description provided for @shareInsuranceEnds.
  ///
  /// In en, this message translates to:
  /// **'Insurance ends'**
  String get shareInsuranceEnds;

  /// No description provided for @shareRevenueEnds.
  ///
  /// In en, this message translates to:
  /// **'Revenue licence ends'**
  String get shareRevenueEnds;

  /// No description provided for @shareTripsLater.
  ///
  /// In en, this message translates to:
  /// **'Publishing trips is not ready yet.'**
  String get shareTripsLater;

  /// No description provided for @shareNoModel.
  ///
  /// In en, this message translates to:
  /// **'My model is not here'**
  String get shareNoModel;

  /// No description provided for @shareModelName.
  ///
  /// In en, this message translates to:
  /// **'Brand, model and year'**
  String get shareModelName;

  /// No description provided for @shareModelAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask us to add it'**
  String get shareModelAsk;

  /// No description provided for @shareModelOpen.
  ///
  /// In en, this message translates to:
  /// **'We are checking this. The answer appears here.'**
  String get shareModelOpen;

  /// No description provided for @shareModelAdded.
  ///
  /// In en, this message translates to:
  /// **'Added. You can choose it in the list now.'**
  String get shareModelAdded;

  /// No description provided for @shareModelRefused.
  ///
  /// In en, this message translates to:
  /// **'We cannot accept this model.'**
  String get shareModelRefused;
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
