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

  /// No description provided for @goHeading.
  ///
  /// In en, this message translates to:
  /// **'Where are you travelling?'**
  String get goHeading;

  /// No description provided for @goSeats.
  ///
  /// In en, this message translates to:
  /// **'Seat Reservation'**
  String get goSeats;

  /// No description provided for @goVan.
  ///
  /// In en, this message translates to:
  /// **'Full Van Hire'**
  String get goVan;

  /// No description provided for @goCar.
  ///
  /// In en, this message translates to:
  /// **'Car Sharing'**
  String get goCar;

  /// No description provided for @goSoon.
  ///
  /// In en, this message translates to:
  /// **'{service} opens soon.'**
  String goSoon(String service);

  /// No description provided for @goSoonHelp.
  ///
  /// In en, this message translates to:
  /// **'You can reserve seats now.'**
  String get goSoonHelp;

  /// No description provided for @goFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get goFrom;

  /// No description provided for @goTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get goTo;

  /// No description provided for @goDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get goDate;

  /// No description provided for @goPassengers.
  ///
  /// In en, this message translates to:
  /// **'Passengers'**
  String get goPassengers;

  /// No description provided for @goFind.
  ///
  /// In en, this message translates to:
  /// **'Find seats'**
  String get goFind;

  /// No description provided for @goDaily.
  ///
  /// In en, this message translates to:
  /// **'See daily vans'**
  String get goDaily;

  /// No description provided for @goPlaces.
  ///
  /// In en, this message translates to:
  /// **'Choose two different places.'**
  String get goPlaces;

  /// No description provided for @goTitle.
  ///
  /// In en, this message translates to:
  /// **'Going home? Share the van.'**
  String get goTitle;

  /// No description provided for @goIntro.
  ///
  /// In en, this message translates to:
  /// **'Vans often drive back empty. Take a seat on one.'**
  String get goIntro;

  /// No description provided for @goChecked.
  ///
  /// In en, this message translates to:
  /// **'Checked vans and drivers'**
  String get goChecked;

  /// No description provided for @goCheckedHelp.
  ///
  /// In en, this message translates to:
  /// **'We check the papers and the seat number first.'**
  String get goCheckedHelp;

  /// No description provided for @goPriceStays.
  ///
  /// In en, this message translates to:
  /// **'The price does not change'**
  String get goPriceStays;

  /// No description provided for @goPriceStaysHelp.
  ///
  /// In en, this message translates to:
  /// **'You pay the price that you booked.'**
  String get goPriceStaysHelp;

  /// No description provided for @findCount.
  ///
  /// In en, this message translates to:
  /// **'Vans with room for {people}: {count}'**
  String findCount(String people, String count);

  /// No description provided for @findTitle.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String findTitle(String from, String to);

  /// No description provided for @findNone.
  ///
  /// In en, this message translates to:
  /// **'No vans with free seats on this day'**
  String get findNone;

  /// No description provided for @findNoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Owners often publish the evening before. Try another day too.'**
  String get findNoneHelp;

  /// No description provided for @findNoneFiltered.
  ///
  /// In en, this message translates to:
  /// **'No van fits these filters'**
  String get findNoneFiltered;

  /// No description provided for @findClear.
  ///
  /// In en, this message translates to:
  /// **'Remove the filters'**
  String get findClear;

  /// No description provided for @findFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get findFilters;

  /// No description provided for @findShow.
  ///
  /// In en, this message translates to:
  /// **'Show vans: {count}'**
  String findShow(String count);

  /// No description provided for @findAir.
  ///
  /// In en, this message translates to:
  /// **'Air conditioning'**
  String get findAir;

  /// No description provided for @findAc.
  ///
  /// In en, this message translates to:
  /// **'AC'**
  String get findAc;

  /// No description provided for @findNoAc.
  ///
  /// In en, this message translates to:
  /// **'Non-AC'**
  String get findNoAc;

  /// No description provided for @findSize.
  ///
  /// In en, this message translates to:
  /// **'Vehicle size (passenger seats)'**
  String get findSize;

  /// No description provided for @findBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get findBrand;

  /// No description provided for @findComfort.
  ///
  /// In en, this message translates to:
  /// **'Comfort'**
  String get findComfort;

  /// No description provided for @findHighRoof.
  ///
  /// In en, this message translates to:
  /// **'High roof'**
  String get findHighRoof;

  /// No description provided for @findKind.
  ///
  /// In en, this message translates to:
  /// **'Kind of trip'**
  String get findKind;

  /// No description provided for @findReturn.
  ///
  /// In en, this message translates to:
  /// **'Return trip'**
  String get findReturn;

  /// No description provided for @findDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily van'**
  String get findDaily;

  /// No description provided for @findPrice.
  ///
  /// In en, this message translates to:
  /// **'Price for a seat'**
  String get findPrice;

  /// No description provided for @findPriceFrom.
  ///
  /// In en, this message translates to:
  /// **'From, LKR'**
  String get findPriceFrom;

  /// No description provided for @findPriceTo.
  ///
  /// In en, this message translates to:
  /// **'To, LKR'**
  String get findPriceTo;

  /// No description provided for @findSeatsLeft.
  ///
  /// In en, this message translates to:
  /// **'Seats left: {count}'**
  String findSeatsLeft(String count);

  /// No description provided for @findPerSeat.
  ///
  /// In en, this message translates to:
  /// **'a seat'**
  String get findPerSeat;

  /// No description provided for @findVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get findVerified;

  /// No description provided for @findBags.
  ///
  /// In en, this message translates to:
  /// **'Large bags: {count}'**
  String findBags(String count);

  /// No description provided for @findBack.
  ///
  /// In en, this message translates to:
  /// **'All vans on {day}'**
  String findBack(String day);

  /// No description provided for @seatChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose seats: {count}'**
  String seatChoose(String count);

  /// No description provided for @seatChooseButton.
  ///
  /// In en, this message translates to:
  /// **'Choose seats'**
  String get seatChooseButton;

  /// No description provided for @seatFront.
  ///
  /// In en, this message translates to:
  /// **'Front of the van'**
  String get seatFront;

  /// No description provided for @seatFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get seatFree;

  /// No description provided for @seatYours.
  ///
  /// In en, this message translates to:
  /// **'Yours'**
  String get seatYours;

  /// No description provided for @seatBooked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get seatBooked;

  /// No description provided for @seatHeld.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get seatHeld;

  /// No description provided for @seatNotSold.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get seatNotSold;

  /// No description provided for @seatWomen.
  ///
  /// In en, this message translates to:
  /// **'Ladies'**
  String get seatWomen;

  /// No description provided for @seatOne.
  ///
  /// In en, this message translates to:
  /// **'Seat {label}'**
  String seatOne(String label);

  /// No description provided for @seatMany.
  ///
  /// In en, this message translates to:
  /// **'Seats {labels}'**
  String seatMany(String labels);

  /// No description provided for @seatNoneChosen.
  ///
  /// In en, this message translates to:
  /// **'No seat chosen'**
  String get seatNoneChosen;

  /// No description provided for @seatHoldNote.
  ///
  /// In en, this message translates to:
  /// **'Someone is paying for a seat on hold. It may become free again.'**
  String get seatHoldNote;

  /// No description provided for @seatWomenNote.
  ///
  /// In en, this message translates to:
  /// **'Seats marked Ladies can be booked for women only.'**
  String get seatWomenNote;

  /// No description provided for @seatFirstNote.
  ///
  /// In en, this message translates to:
  /// **'Nobody has booked yet. If someone hires the full van first, these seats are no longer for sale.'**
  String get seatFirstNote;

  /// No description provided for @tripDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip details'**
  String get tripDetailsTitle;

  /// No description provided for @tripInVan.
  ///
  /// In en, this message translates to:
  /// **'In this van'**
  String get tripInVan;

  /// No description provided for @tripSeatCount.
  ///
  /// In en, this message translates to:
  /// **'Passenger seats: {count}'**
  String tripSeatCount(String count);

  /// No description provided for @tripCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling'**
  String get tripCancelling;

  /// No description provided for @refundStepDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days or more before departure: {percent}% back'**
  String refundStepDays(String days, String percent);

  /// No description provided for @refundStepHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours or more before departure: {percent}% back'**
  String refundStepHours(String hours, String percent);

  /// No description provided for @refundStepLast.
  ///
  /// In en, this message translates to:
  /// **'Later, until departure: {percent}% back'**
  String refundStepLast(String percent);

  /// No description provided for @refundStepAll.
  ///
  /// In en, this message translates to:
  /// **'Until departure: {percent}% back'**
  String refundStepAll(String percent);

  /// No description provided for @refundStepNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing comes back after the departure.'**
  String get refundStepNone;

  /// No description provided for @cancelNow.
  ///
  /// In en, this message translates to:
  /// **'You get {percent}% back if you cancel until {time}.'**
  String cancelNow(String percent, String time);

  /// No description provided for @payEachSeat.
  ///
  /// In en, this message translates to:
  /// **'Each seat'**
  String get payEachSeat;

  /// No description provided for @payYourSeats.
  ///
  /// In en, this message translates to:
  /// **'Your seats'**
  String get payYourSeats;

  /// No description provided for @payTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get payTotal;

  /// No description provided for @goOn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get goOn;

  /// No description provided for @stopsTitle.
  ///
  /// In en, this message translates to:
  /// **'Pickup and drop-off'**
  String get stopsTitle;

  /// No description provided for @stopsPickup.
  ///
  /// In en, this message translates to:
  /// **'Where do we pick you up?'**
  String get stopsPickup;

  /// No description provided for @stopsDropoff.
  ///
  /// In en, this message translates to:
  /// **'Where do you get off?'**
  String get stopsDropoff;

  /// No description provided for @whoTitle.
  ///
  /// In en, this message translates to:
  /// **'Who is travelling?'**
  String get whoTitle;

  /// No description provided for @whoYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get whoYou;

  /// No description provided for @whoWomanNeeded.
  ///
  /// In en, this message translates to:
  /// **'This seat can be booked for a woman only. Choose another seat.'**
  String get whoWomanNeeded;

  /// No description provided for @whoPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The company and the driver see only how many women and men travel. Our team shows them names, numbers and places before the trip.'**
  String get whoPrivacy;

  /// No description provided for @whoPay.
  ///
  /// In en, this message translates to:
  /// **'Continue to payment'**
  String get whoPay;

  /// No description provided for @payTitle.
  ///
  /// In en, this message translates to:
  /// **'Review and pay'**
  String get payTitle;

  /// No description provided for @payHeld.
  ///
  /// In en, this message translates to:
  /// **'Your seats are held for {time}'**
  String payHeld(String time);

  /// No description provided for @payLine.
  ///
  /// In en, this message translates to:
  /// **'Seats: {count} × {price}'**
  String payLine(String count, String price);

  /// No description provided for @payNoChange.
  ///
  /// In en, this message translates to:
  /// **'This price will not change. Any extra needs your approval first.'**
  String get payNoChange;

  /// No description provided for @noticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your van may change'**
  String get noticeTitle;

  /// No description provided for @noticeText.
  ///
  /// In en, this message translates to:
  /// **'Your booking may be transferred to another suitable van operating on the same route and date if the original van does not receive sufficient bookings. You will be notified in advance and provided with updated vehicle and travel details.'**
  String get noticeText;

  /// No description provided for @noticeRight.
  ///
  /// In en, this message translates to:
  /// **'If that happens, you can say no and choose a refund or another trip.'**
  String get noticeRight;

  /// No description provided for @noticeTick.
  ///
  /// In en, this message translates to:
  /// **'I understand that my van may change'**
  String get noticeTick;

  /// No description provided for @payButton.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}'**
  String payButton(String amount);

  /// No description provided for @payTick.
  ///
  /// In en, this message translates to:
  /// **'Tick the box above to pay'**
  String get payTick;

  /// No description provided for @payGiveUp.
  ///
  /// In en, this message translates to:
  /// **'Give up these seats'**
  String get payGiveUp;

  /// No description provided for @payNotYet.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available yet. Your seats go back on sale when the time is over.'**
  String get payNotYet;

  /// No description provided for @payTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test payment'**
  String get payTestTitle;

  /// No description provided for @payTestHelp.
  ///
  /// In en, this message translates to:
  /// **'No payment company is connected yet. No money is taken. Choose how the test ends.'**
  String get payTestHelp;

  /// No description provided for @payTestGood.
  ///
  /// In en, this message translates to:
  /// **'Payment works'**
  String get payTestGood;

  /// No description provided for @payTestBad.
  ///
  /// In en, this message translates to:
  /// **'Payment fails'**
  String get payTestBad;

  /// No description provided for @payFailed.
  ///
  /// In en, this message translates to:
  /// **'The payment did not work. Nothing was taken. You can try again.'**
  String get payFailed;

  /// No description provided for @payTooLate.
  ///
  /// In en, this message translates to:
  /// **'Your payment came after the seats were gone. We will send the money back.'**
  String get payTooLate;

  /// No description provided for @payOver.
  ///
  /// In en, this message translates to:
  /// **'Your time is over'**
  String get payOver;

  /// No description provided for @payOverHelp.
  ///
  /// In en, this message translates to:
  /// **'The seats went back on sale. Nothing was taken from you. Choose again to continue.'**
  String get payOverHelp;

  /// No description provided for @payChooseAgain.
  ///
  /// In en, this message translates to:
  /// **'Choose seats again'**
  String get payChooseAgain;

  /// No description provided for @bookedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your seats are booked'**
  String get bookedTitle;

  /// No description provided for @bookedReference.
  ///
  /// In en, this message translates to:
  /// **'Booking {reference}'**
  String bookedReference(String reference);

  /// No description provided for @bookedVan.
  ///
  /// In en, this message translates to:
  /// **'Van {plate}, driver {driver}'**
  String bookedVan(String plate, String driver);

  /// No description provided for @ticketYours.
  ///
  /// In en, this message translates to:
  /// **'Your tickets'**
  String get ticketYours;

  /// No description provided for @ticketShow.
  ///
  /// In en, this message translates to:
  /// **'Show my tickets'**
  String get ticketShow;

  /// No description provided for @ticketReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to board'**
  String get ticketReady;

  /// No description provided for @ticketUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get ticketUsed;

  /// No description provided for @ticketPassenger.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get ticketPassenger;

  /// No description provided for @ticketSeat.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get ticketSeat;

  /// No description provided for @ticketHelp.
  ///
  /// In en, this message translates to:
  /// **'Show this to the driver. It works once.'**
  String get ticketHelp;

  /// No description provided for @mineTitle.
  ///
  /// In en, this message translates to:
  /// **'My trips'**
  String get mineTitle;

  /// No description provided for @mineComing.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get mineComing;

  /// No description provided for @minePast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get minePast;

  /// No description provided for @mineNone.
  ///
  /// In en, this message translates to:
  /// **'You have no trips yet.'**
  String get mineNone;

  /// No description provided for @minePay.
  ///
  /// In en, this message translates to:
  /// **'Pay now'**
  String get minePay;

  /// No description provided for @mineUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid yet'**
  String get mineUnpaid;

  /// No description provided for @mineConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get mineConfirmed;

  /// No description provided for @mineCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get mineCompleted;

  /// No description provided for @mineCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get mineCancelled;

  /// No description provided for @mineExpired.
  ///
  /// In en, this message translates to:
  /// **'Not paid in time'**
  String get mineExpired;

  /// No description provided for @mineMissed.
  ///
  /// In en, this message translates to:
  /// **'Did not travel'**
  String get mineMissed;

  /// No description provided for @errorSeatTaken.
  ///
  /// In en, this message translates to:
  /// **'One of these seats is not free any more. Choose another seat.'**
  String get errorSeatTaken;

  /// No description provided for @errorTripGone.
  ///
  /// In en, this message translates to:
  /// **'This trip cannot be booked any more. Look for another van.'**
  String get errorTripGone;

  /// No description provided for @errorManyUnpaid.
  ///
  /// In en, this message translates to:
  /// **'You have other bookings that are not paid. Pay or give them up first.'**
  String get errorManyUnpaid;

  /// No description provided for @errorPassengers.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to 20.'**
  String get errorPassengers;

  /// No description provided for @findAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get findAfternoon;

  /// No description provided for @findEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get findEvening;

  /// No description provided for @hireFind.
  ///
  /// In en, this message translates to:
  /// **'Find full vans'**
  String get hireFind;

  /// No description provided for @hireTitle.
  ///
  /// In en, this message translates to:
  /// **'Full vans, {from} to {to}'**
  String hireTitle(String from, String to);

  /// No description provided for @hireCount.
  ///
  /// In en, this message translates to:
  /// **'Full vans at a fixed price: {count}'**
  String hireCount(String count);

  /// No description provided for @hireNone.
  ///
  /// In en, this message translates to:
  /// **'No full van has a fixed price on this day'**
  String get hireNone;

  /// No description provided for @hireThePrice.
  ///
  /// In en, this message translates to:
  /// **'the full van'**
  String get hireThePrice;

  /// No description provided for @hireOther.
  ///
  /// In en, this message translates to:
  /// **'Need something different?'**
  String get hireOther;

  /// No description provided for @hireOtherHelp.
  ///
  /// In en, this message translates to:
  /// **'Tell owners your time, stops and bags. They send you a price.'**
  String get hireOtherHelp;

  /// No description provided for @hireAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask owners for a price'**
  String get hireAsk;

  /// No description provided for @hireOnlyYou.
  ///
  /// In en, this message translates to:
  /// **'Only your group travels'**
  String get hireOnlyYou;

  /// No description provided for @hireFirstNote.
  ///
  /// In en, this message translates to:
  /// **'This van can also be booked by the seat. The first confirmed booking decides, so pay to make it yours.'**
  String get hireFirstNote;

  /// No description provided for @hireButton.
  ///
  /// In en, this message translates to:
  /// **'Hire the full van'**
  String get hireButton;

  /// No description provided for @hireContact.
  ///
  /// In en, this message translates to:
  /// **'Who can the driver call?'**
  String get hireContact;

  /// No description provided for @hireVan.
  ///
  /// In en, this message translates to:
  /// **'Full van'**
  String get hireVan;

  /// No description provided for @hirePeople.
  ///
  /// In en, this message translates to:
  /// **'{count} passengers'**
  String hirePeople(String count);

  /// No description provided for @hireHeld.
  ///
  /// In en, this message translates to:
  /// **'This van is held for {time}'**
  String hireHeld(String time);

  /// No description provided for @hirePayNotYet.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available yet. The van becomes free again when the time is over.'**
  String get hirePayNotYet;

  /// No description provided for @hireGiveUp.
  ///
  /// In en, this message translates to:
  /// **'Give up this van'**
  String get hireGiveUp;

  /// No description provided for @hireOverHelp.
  ///
  /// In en, this message translates to:
  /// **'The van is no longer held. Nothing was taken from you.'**
  String get hireOverHelp;

  /// No description provided for @hireBooked.
  ///
  /// In en, this message translates to:
  /// **'Your van is booked'**
  String get hireBooked;

  /// No description provided for @hireAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask for a private van'**
  String get hireAskTitle;

  /// No description provided for @hireTime.
  ///
  /// In en, this message translates to:
  /// **'Pickup time'**
  String get hireTime;

  /// No description provided for @hireBags.
  ///
  /// In en, this message translates to:
  /// **'Large bags'**
  String get hireBags;

  /// No description provided for @hireSize.
  ///
  /// In en, this message translates to:
  /// **'Vehicle size'**
  String get hireSize;

  /// No description provided for @hireAnySize.
  ///
  /// In en, this message translates to:
  /// **'Any size that fits'**
  String get hireAnySize;

  /// No description provided for @hireAc.
  ///
  /// In en, this message translates to:
  /// **'Air conditioned'**
  String get hireAc;

  /// No description provided for @hireNote.
  ///
  /// In en, this message translates to:
  /// **'Anything owners should know?'**
  String get hireNote;

  /// No description provided for @hireSend.
  ///
  /// In en, this message translates to:
  /// **'Send to owners'**
  String get hireSend;

  /// No description provided for @hireFree.
  ///
  /// In en, this message translates to:
  /// **'Free. You pay only if you accept a price.'**
  String get hireFree;

  /// No description provided for @hirePrices.
  ///
  /// In en, this message translates to:
  /// **'Prices for you: {count}'**
  String hirePrices(String count);

  /// No description provided for @hireWaiting.
  ///
  /// In en, this message translates to:
  /// **'No price yet. Owners can answer until {time}.'**
  String hireWaiting(String time);

  /// No description provided for @hireValid.
  ///
  /// In en, this message translates to:
  /// **'You can accept a price until {time}.'**
  String hireValid(String time);

  /// No description provided for @hireAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get hireAccept;

  /// No description provided for @hireIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get hireIncluded;

  /// No description provided for @hireExtra.
  ///
  /// In en, this message translates to:
  /// **'You pay extra'**
  String get hireExtra;

  /// No description provided for @hireFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get hireFuel;

  /// No description provided for @hireTolls.
  ///
  /// In en, this message translates to:
  /// **'Tolls'**
  String get hireTolls;

  /// No description provided for @hireParking.
  ///
  /// In en, this message translates to:
  /// **'Parking'**
  String get hireParking;

  /// No description provided for @hireWaitingHours.
  ///
  /// In en, this message translates to:
  /// **'Waiting, hours: {count}'**
  String hireWaitingHours(String count);

  /// No description provided for @hireExtraHour.
  ///
  /// In en, this message translates to:
  /// **'{amount} for each extra waiting hour'**
  String hireExtraHour(String amount);

  /// No description provided for @hireStop.
  ///
  /// In en, this message translates to:
  /// **'Stop asking'**
  String get hireStop;

  /// No description provided for @hireMine.
  ///
  /// In en, this message translates to:
  /// **'Your price requests'**
  String get hireMine;

  /// No description provided for @hireOpen.
  ///
  /// In en, this message translates to:
  /// **'Waiting for prices'**
  String get hireOpen;

  /// No description provided for @hireEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get hireEnded;

  /// No description provided for @hireSee.
  ///
  /// In en, this message translates to:
  /// **'See the prices'**
  String get hireSee;

  /// No description provided for @hireBeingPaid.
  ///
  /// In en, this message translates to:
  /// **'You are paying this price'**
  String get hireBeingPaid;

  /// No description provided for @errorVanGone.
  ///
  /// In en, this message translates to:
  /// **'This van is no longer free. Choose another one.'**
  String get errorVanGone;

  /// No description provided for @errorVanSmall.
  ///
  /// In en, this message translates to:
  /// **'This van does not have enough seats.'**
  String get errorVanSmall;

  /// No description provided for @errorHireTime.
  ///
  /// In en, this message translates to:
  /// **'Choose a time at least 3 hours from now.'**
  String get errorHireTime;

  /// No description provided for @errorHirePaying.
  ///
  /// In en, this message translates to:
  /// **'You have already accepted a price. Pay or give up that booking first.'**
  String get errorHirePaying;

  /// No description provided for @errorHireMany.
  ///
  /// In en, this message translates to:
  /// **'You have too many open requests. Stop one of them first.'**
  String get errorHireMany;

  /// No description provided for @errorHireEnded.
  ///
  /// In en, this message translates to:
  /// **'This request has already ended.'**
  String get errorHireEnded;

  /// No description provided for @errorBags.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 0 to 100.'**
  String get errorBags;

  /// No description provided for @extraTitle.
  ///
  /// In en, this message translates to:
  /// **'Extra charge'**
  String get extraTitle;

  /// No description provided for @extraMany.
  ///
  /// In en, this message translates to:
  /// **'Extra charges'**
  String get extraMany;

  /// No description provided for @extraAsks.
  ///
  /// In en, this message translates to:
  /// **'{company} asks for'**
  String extraAsks(String company);

  /// No description provided for @extraRule.
  ///
  /// In en, this message translates to:
  /// **'Nothing is added unless you approve. The trip goes ahead either way.'**
  String get extraRule;

  /// No description provided for @extraApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve {amount}'**
  String extraApprove(String amount);

  /// No description provided for @extraReject.
  ///
  /// In en, this message translates to:
  /// **'Do not approve'**
  String get extraReject;

  /// No description provided for @extraAgreed.
  ///
  /// In en, this message translates to:
  /// **'Agreed price'**
  String get extraAgreed;

  /// No description provided for @extraThis.
  ///
  /// In en, this message translates to:
  /// **'This extra'**
  String get extraThis;

  /// No description provided for @extraEarlier.
  ///
  /// In en, this message translates to:
  /// **'Extras approved before'**
  String get extraEarlier;

  /// No description provided for @extraTotal.
  ///
  /// In en, this message translates to:
  /// **'New total'**
  String get extraTotal;

  /// No description provided for @extraLook.
  ///
  /// In en, this message translates to:
  /// **'See and answer'**
  String get extraLook;

  /// No description provided for @extraWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your answer'**
  String get extraWaiting;

  /// No description provided for @extraApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved, not paid yet'**
  String get extraApproved;

  /// No description provided for @extraRejected.
  ///
  /// In en, this message translates to:
  /// **'Not approved'**
  String get extraRejected;

  /// No description provided for @extraPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get extraPaid;

  /// No description provided for @extraGone.
  ///
  /// In en, this message translates to:
  /// **'This charge was already answered, paid or taken back.'**
  String get extraGone;

  /// No description provided for @extraPayNotYet.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available yet. Your approval is saved.'**
  String get extraPayNotYet;

  /// No description provided for @extraRefund.
  ///
  /// In en, this message translates to:
  /// **'This charge was taken back while you paid. The money goes back to you.'**
  String get extraRefund;

  /// No description provided for @extraWaitTime.
  ///
  /// In en, this message translates to:
  /// **'Waiting time'**
  String get extraWaitTime;

  /// No description provided for @extraStop.
  ///
  /// In en, this message translates to:
  /// **'Extra stop'**
  String get extraStop;

  /// No description provided for @extraRoute.
  ///
  /// In en, this message translates to:
  /// **'Change of route'**
  String get extraRoute;

  /// No description provided for @extraNight.
  ///
  /// In en, this message translates to:
  /// **'Night charge'**
  String get extraNight;

  /// No description provided for @extraToll.
  ///
  /// In en, this message translates to:
  /// **'Toll'**
  String get extraToll;

  /// No description provided for @extraParking.
  ///
  /// In en, this message translates to:
  /// **'Parking'**
  String get extraParking;

  /// No description provided for @extraOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get extraOther;

  /// No description provided for @extraTakenBack.
  ///
  /// In en, this message translates to:
  /// **'Taken back'**
  String get extraTakenBack;

  /// No description provided for @movedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your van has changed'**
  String get movedTitle;

  /// No description provided for @movedTo.
  ///
  /// In en, this message translates to:
  /// **'You have been moved to {company}'**
  String movedTo(String company);

  /// No description provided for @movedWhy.
  ///
  /// In en, this message translates to:
  /// **'Few people booked the {company} van. You now have a seat in another van on the same route and date.'**
  String movedWhy(String company);

  /// No description provided for @movedCanSay.
  ///
  /// In en, this message translates to:
  /// **'You can say no.'**
  String get movedCanSay;

  /// No description provided for @movedChanges.
  ///
  /// In en, this message translates to:
  /// **'What changes'**
  String get movedChanges;

  /// No description provided for @movedCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get movedCompany;

  /// No description provided for @movedLeaves.
  ///
  /// In en, this message translates to:
  /// **'Leaves'**
  String get movedLeaves;

  /// No description provided for @movedSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get movedSeats;

  /// No description provided for @movedPaid.
  ///
  /// In en, this message translates to:
  /// **'You paid'**
  String get movedPaid;

  /// No description provided for @movedMore.
  ///
  /// In en, this message translates to:
  /// **'More to pay'**
  String get movedMore;

  /// No description provided for @movedProtected.
  ///
  /// In en, this message translates to:
  /// **'Your confirmed price is protected, whatever {company} charges.'**
  String movedProtected(String company);

  /// No description provided for @movedAnswerBy.
  ///
  /// In en, this message translates to:
  /// **'Please answer by {time}.'**
  String movedAnswerBy(String time);

  /// No description provided for @movedSilent.
  ///
  /// In en, this message translates to:
  /// **'If you do not answer, you travel with {company}.'**
  String movedSilent(String company);

  /// No description provided for @movedSilentRefund.
  ///
  /// In en, this message translates to:
  /// **'If you do not answer, you get your money back.'**
  String get movedSilentRefund;

  /// No description provided for @movedOk.
  ///
  /// In en, this message translates to:
  /// **'OK, show my new ticket'**
  String get movedOk;

  /// No description provided for @movedOther.
  ///
  /// In en, this message translates to:
  /// **'Choose another trip'**
  String get movedOther;

  /// No description provided for @movedNo.
  ///
  /// In en, this message translates to:
  /// **'No, refund me'**
  String get movedNo;

  /// No description provided for @movedOtherHelp.
  ///
  /// In en, this message translates to:
  /// **'These vans run on the same route and date. You pay nothing more, whatever the seat price is.'**
  String get movedOtherHelp;

  /// No description provided for @movedNone.
  ///
  /// In en, this message translates to:
  /// **'No other van has enough free seats for you.'**
  String get movedNone;

  /// No description provided for @movedTake.
  ///
  /// In en, this message translates to:
  /// **'Take this trip'**
  String get movedTake;

  /// No description provided for @movedNoTrip.
  ///
  /// In en, this message translates to:
  /// **'No trip suits me, refund me'**
  String get movedNoTrip;

  /// No description provided for @movedFree.
  ///
  /// In en, this message translates to:
  /// **'Free seats: {count}'**
  String movedFree(String count);

  /// No description provided for @movedSure.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip and get your money back?'**
  String get movedSure;

  /// No description provided for @movedFee.
  ///
  /// In en, this message translates to:
  /// **'Cancellation fee'**
  String get movedFee;

  /// No description provided for @movedBack.
  ///
  /// In en, this message translates to:
  /// **'You get back'**
  String get movedBack;

  /// No description provided for @movedNoFee.
  ///
  /// In en, this message translates to:
  /// **'There is no fee, because the change did not come from you.'**
  String get movedNoFee;

  /// No description provided for @movedSeatGone.
  ///
  /// In en, this message translates to:
  /// **'Your seat is given to someone else.'**
  String get movedSeatGone;

  /// No description provided for @movedRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund {amount}'**
  String movedRefund(String amount);

  /// No description provided for @movedGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get movedGoBack;

  /// No description provided for @movedRefused.
  ///
  /// In en, this message translates to:
  /// **'You refused the move'**
  String get movedRefused;

  /// No description provided for @movedRefusedHelp.
  ///
  /// In en, this message translates to:
  /// **'The trip is cancelled. We tell you when your money is sent.'**
  String get movedRefusedHelp;

  /// No description provided for @movedLook.
  ///
  /// In en, this message translates to:
  /// **'See the change and answer'**
  String get movedLook;

  /// No description provided for @movedNewTrip.
  ///
  /// In en, this message translates to:
  /// **'Your new trip is booked'**
  String get movedNewTrip;

  /// No description provided for @errorMoveGone.
  ///
  /// In en, this message translates to:
  /// **'This trip can no longer be chosen. Choose again.'**
  String get errorMoveGone;

  /// No description provided for @errorMoveAnswered.
  ///
  /// In en, this message translates to:
  /// **'The time to answer is over, or you have already answered.'**
  String get errorMoveAnswered;

  /// No description provided for @cancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this booking?'**
  String get cancelTitle;

  /// No description provided for @cancelLink.
  ///
  /// In en, this message translates to:
  /// **'Cancel this booking'**
  String get cancelLink;

  /// No description provided for @cancelBackTo.
  ///
  /// In en, this message translates to:
  /// **'The money goes back the way you paid.'**
  String get cancelBackTo;

  /// No description provided for @cancelGone.
  ///
  /// In en, this message translates to:
  /// **'Your ticket stops working and others can book your place.'**
  String get cancelGone;

  /// No description provided for @cancelDo.
  ///
  /// In en, this message translates to:
  /// **'Cancel and refund {amount}'**
  String cancelDo(String amount);

  /// No description provided for @cancelDoNone.
  ///
  /// In en, this message translates to:
  /// **'Cancel without a refund'**
  String get cancelDoNone;

  /// No description provided for @cancelKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my booking'**
  String get cancelKeep;

  /// No description provided for @refundTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refundTitle;

  /// No description provided for @refundOnWay.
  ///
  /// In en, this message translates to:
  /// **'On its way to you'**
  String get refundOnWay;

  /// No description provided for @refundBack.
  ///
  /// In en, this message translates to:
  /// **'Paid back to you'**
  String get refundBack;

  /// No description provided for @refundCheck.
  ///
  /// In en, this message translates to:
  /// **'We are checking this refund'**
  String get refundCheck;

  /// No description provided for @refundRefused.
  ///
  /// In en, this message translates to:
  /// **'This refund was not approved'**
  String get refundRefused;

  /// No description provided for @refundCancelled.
  ///
  /// In en, this message translates to:
  /// **'You cancelled the booking'**
  String get refundCancelled;

  /// No description provided for @refundCompany.
  ///
  /// In en, this message translates to:
  /// **'The company cancelled the trip'**
  String get refundCompany;

  /// No description provided for @refundTwice.
  ///
  /// In en, this message translates to:
  /// **'You paid twice'**
  String get refundTwice;

  /// No description provided for @refundLate.
  ///
  /// In en, this message translates to:
  /// **'Your payment came too late'**
  String get refundLate;

  /// No description provided for @refundAmount.
  ///
  /// In en, this message translates to:
  /// **'The amount was not right'**
  String get refundAmount;

  /// No description provided for @refundApproved.
  ///
  /// In en, this message translates to:
  /// **'Refund approved'**
  String get refundApproved;

  /// No description provided for @refundSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to your bank'**
  String get refundSent;

  /// No description provided for @refundReceived.
  ///
  /// In en, this message translates to:
  /// **'Money received'**
  String get refundReceived;

  /// No description provided for @refundNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get refundNotYet;

  /// No description provided for @refundDepends.
  ///
  /// In en, this message translates to:
  /// **'Depends on your bank'**
  String get refundDepends;

  /// No description provided for @refundExtra.
  ///
  /// In en, this message translates to:
  /// **'For an extra charge'**
  String get refundExtra;

  /// No description provided for @refundTest.
  ///
  /// In en, this message translates to:
  /// **'Test only. No real money moves, because no payment company is connected yet.'**
  String get refundTest;

  /// No description provided for @refundNone.
  ///
  /// In en, this message translates to:
  /// **'No refund is due for this booking.'**
  String get refundNone;

  /// No description provided for @mineDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get mineDetails;

  /// No description provided for @errorCancelChanged.
  ///
  /// In en, this message translates to:
  /// **'The refund has changed. Check the new amount.'**
  String get errorCancelChanged;

  /// No description provided for @errorCancelMove.
  ///
  /// In en, this message translates to:
  /// **'Your van has changed. Answer that first.'**
  String get errorCancelMove;

  /// No description provided for @errorCancelLate.
  ///
  /// In en, this message translates to:
  /// **'This booking can no longer be cancelled.'**
  String get errorCancelLate;

  /// No description provided for @goTrips.
  ///
  /// In en, this message translates to:
  /// **'Your trips'**
  String get goTrips;

  /// No description provided for @goTripsNone.
  ///
  /// In en, this message translates to:
  /// **'You have no trips now.'**
  String get goTripsNone;

  /// No description provided for @goTripsPast.
  ///
  /// In en, this message translates to:
  /// **'Finished trips'**
  String get goTripsPast;

  /// No description provided for @goSold.
  ///
  /// In en, this message translates to:
  /// **'{sold} of {count} seats sold'**
  String goSold(String sold, String count);

  /// No description provided for @goNew.
  ///
  /// In en, this message translates to:
  /// **'New trip for you'**
  String get goNew;

  /// No description provided for @goAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get goAccept;

  /// No description provided for @goAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get goAccepted;

  /// No description provided for @goCannot.
  ///
  /// In en, this message translates to:
  /// **'If you cannot drive this trip, call your company.'**
  String get goCannot;

  /// No description provided for @goStart.
  ///
  /// In en, this message translates to:
  /// **'Start this trip'**
  String get goStart;

  /// No description provided for @goStartFrom.
  ///
  /// In en, this message translates to:
  /// **'You can start it from {time}.'**
  String goStartFrom(String time);

  /// No description provided for @goFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish this trip'**
  String get goFinish;

  /// No description provided for @goFinishSure.
  ///
  /// In en, this message translates to:
  /// **'Have all passengers got off?'**
  String get goFinishSure;

  /// No description provided for @goFinishYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, finish the trip'**
  String get goFinishYes;

  /// No description provided for @goNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get goNotYet;

  /// No description provided for @goOnRoad.
  ///
  /// In en, this message translates to:
  /// **'On the road'**
  String get goOnRoad;

  /// No description provided for @goDone.
  ///
  /// In en, this message translates to:
  /// **'Trip complete'**
  String get goDone;

  /// No description provided for @goDoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Check the van for bags before you leave.'**
  String get goDoneHelp;

  /// No description provided for @goPassengersCount.
  ///
  /// In en, this message translates to:
  /// **'Passengers: {count}'**
  String goPassengersCount(String count);

  /// No description provided for @goGetOn.
  ///
  /// In en, this message translates to:
  /// **'{count} get on'**
  String goGetOn(String count);

  /// No description provided for @goGetOff.
  ///
  /// In en, this message translates to:
  /// **'{count} get off'**
  String goGetOff(String count);

  /// No description provided for @goNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody has booked yet.'**
  String get goNobody;

  /// No description provided for @errorGoEarly.
  ///
  /// In en, this message translates to:
  /// **'A trip can be started from one hour before it leaves.'**
  String get errorGoEarly;

  /// No description provided for @errorGoFinishEarly.
  ///
  /// In en, this message translates to:
  /// **'A trip cannot be finished before the time it leaves.'**
  String get errorGoFinishEarly;

  /// No description provided for @errorGoNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody has booked this trip, so it cannot be started.'**
  String get errorGoNobody;

  /// No description provided for @errorGoBlocked.
  ///
  /// In en, this message translates to:
  /// **'The van or the driver is still on another trip, or may not drive any more.'**
  String get errorGoBlocked;

  /// No description provided for @errorGoChanged.
  ///
  /// In en, this message translates to:
  /// **'This trip has changed. Please look again.'**
  String get errorGoChanged;

  /// No description provided for @earnTitle.
  ///
  /// In en, this message translates to:
  /// **'Earnings and payouts'**
  String get earnTitle;

  /// No description provided for @earnNext.
  ///
  /// In en, this message translates to:
  /// **'Next payout, {day}'**
  String earnNext(String day);

  /// No description provided for @earnTo.
  ///
  /// In en, this message translates to:
  /// **'To {bank}, ending {digits}'**
  String earnTo(String bank, String digits);

  /// No description provided for @earnNoBank.
  ///
  /// In en, this message translates to:
  /// **'We can pay you only after your bank account is approved.'**
  String get earnNoBank;

  /// No description provided for @earnWaiting.
  ///
  /// In en, this message translates to:
  /// **'Not paid out yet'**
  String get earnWaiting;

  /// No description provided for @earnWaitingHelp.
  ///
  /// In en, this message translates to:
  /// **'A trip joins a payout when it is finished and the payment company has paid us. That can take 2 days.'**
  String get earnWaitingHelp;

  /// No description provided for @earnNoneWaiting.
  ///
  /// In en, this message translates to:
  /// **'No earnings are waiting.'**
  String get earnNoneWaiting;

  /// No description provided for @earnEarlier.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get earnEarlier;

  /// No description provided for @earnNone.
  ///
  /// In en, this message translates to:
  /// **'No payouts yet.'**
  String get earnNone;

  /// No description provided for @earnTrip.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get earnTrip;

  /// No description provided for @earnVan.
  ///
  /// In en, this message translates to:
  /// **'Van'**
  String get earnVan;

  /// No description provided for @earnPaid.
  ///
  /// In en, this message translates to:
  /// **'Passengers paid'**
  String get earnPaid;

  /// No description provided for @earnCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission'**
  String get earnCommission;

  /// No description provided for @earnMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved passengers'**
  String get earnMoved;

  /// No description provided for @earnBefore.
  ///
  /// In en, this message translates to:
  /// **'Brought forward'**
  String get earnBefore;

  /// No description provided for @earnYouGet.
  ///
  /// In en, this message translates to:
  /// **'You get'**
  String get earnYouGet;

  /// No description provided for @earnExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get earnExpected;

  /// No description provided for @earnDay.
  ///
  /// In en, this message translates to:
  /// **'Payout day'**
  String get earnDay;

  /// No description provided for @earnAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get earnAmount;

  /// No description provided for @earnReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get earnReference;

  /// No description provided for @earnState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get earnState;

  /// No description provided for @earnStatement.
  ///
  /// In en, this message translates to:
  /// **'Your statement'**
  String get earnStatement;

  /// No description provided for @earnOpen.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get earnOpen;

  /// No description provided for @earnOf.
  ///
  /// In en, this message translates to:
  /// **'Payout on {day}'**
  String earnOf(String day);

  /// No description provided for @earnTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips in this payout'**
  String get earnTrips;

  /// No description provided for @earnTripOpen.
  ///
  /// In en, this message translates to:
  /// **'Trip not finished'**
  String get earnTripOpen;

  /// No description provided for @earnOnWay.
  ///
  /// In en, this message translates to:
  /// **'Card money on its way'**
  String get earnOnWay;

  /// No description provided for @earnReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get earnReady;

  /// No description provided for @payToApprove.
  ///
  /// In en, this message translates to:
  /// **'Waits for approval'**
  String get payToApprove;

  /// No description provided for @payNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Waits for a bank account'**
  String get payNoAccount;

  /// No description provided for @paySent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the bank'**
  String get paySent;

  /// No description provided for @payDone.
  ///
  /// In en, this message translates to:
  /// **'In your bank'**
  String get payDone;

  /// No description provided for @payReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned by the bank'**
  String get payReturned;

  /// No description provided for @payOnHold.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get payOnHold;

  /// No description provided for @payHeldNote.
  ///
  /// In en, this message translates to:
  /// **'Your payouts are on hold since {day}. We are checking something first and will contact you. Your earnings are safe.'**
  String payHeldNote(String day);

  /// No description provided for @payNextTime.
  ///
  /// In en, this message translates to:
  /// **'Moves to the next payout'**
  String get payNextTime;

  /// No description provided for @payNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to pay'**
  String get payNothing;

  /// No description provided for @errorPayoutNone.
  ///
  /// In en, this message translates to:
  /// **'This payout does not exist.'**
  String get errorPayoutNone;

  /// No description provided for @earnLeaves.
  ///
  /// In en, this message translates to:
  /// **'Departure'**
  String get earnLeaves;

  /// No description provided for @cashHow.
  ///
  /// In en, this message translates to:
  /// **'How do you want to pay?'**
  String get cashHow;

  /// No description provided for @cashOnline.
  ///
  /// In en, this message translates to:
  /// **'Pay online now'**
  String get cashOnline;

  /// No description provided for @cashDriver.
  ///
  /// In en, this message translates to:
  /// **'Cash to the driver'**
  String get cashDriver;

  /// No description provided for @cashWhen.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount} when you board'**
  String cashWhen(String amount);

  /// No description provided for @cashSame.
  ///
  /// In en, this message translates to:
  /// **'The price is the same for card and cash.'**
  String get cashSame;

  /// No description provided for @cashBook.
  ///
  /// In en, this message translates to:
  /// **'Book my seats'**
  String get cashBook;

  /// No description provided for @cashBookVan.
  ///
  /// In en, this message translates to:
  /// **'Book this van'**
  String get cashBookVan;

  /// No description provided for @cashTick.
  ///
  /// In en, this message translates to:
  /// **'Tick the box above to book'**
  String get cashTick;

  /// No description provided for @cashBring.
  ///
  /// In en, this message translates to:
  /// **'Bring {amount} in cash'**
  String cashBring(String amount);

  /// No description provided for @cashPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid to the driver'**
  String get cashPaid;

  /// No description provided for @cashLeft.
  ///
  /// In en, this message translates to:
  /// **'Still to pay'**
  String get cashLeft;

  /// No description provided for @cashReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt {reference}'**
  String cashReceipt(String reference);

  /// No description provided for @cashFare.
  ///
  /// In en, this message translates to:
  /// **'Fare'**
  String get cashFare;

  /// No description provided for @cashNothing.
  ///
  /// In en, this message translates to:
  /// **'You pay nothing, because you have not paid the driver yet.'**
  String get cashNothing;

  /// No description provided for @cashCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel the booking'**
  String get cashCancel;

  /// No description provided for @cashSure.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip?'**
  String get cashSure;

  /// No description provided for @cashRefuse.
  ///
  /// In en, this message translates to:
  /// **'No, cancel my trip'**
  String get cashRefuse;

  /// No description provided for @cashNoTrip.
  ///
  /// In en, this message translates to:
  /// **'No trip suits me, cancel my booking'**
  String get cashNoTrip;

  /// No description provided for @cashSilent.
  ///
  /// In en, this message translates to:
  /// **'If you do not answer, your booking is cancelled.'**
  String get cashSilent;

  /// No description provided for @errorCashOff.
  ///
  /// In en, this message translates to:
  /// **'Cash is not possible for this trip any more. Please pay online.'**
  String get errorCashOff;

  /// No description provided for @errorCashMany.
  ///
  /// In en, this message translates to:
  /// **'You already have 3 open bookings with cash. Please pay online for this one.'**
  String get errorCashMany;

  /// No description provided for @cashTitle.
  ///
  /// In en, this message translates to:
  /// **'Cash from passengers'**
  String get cashTitle;

  /// No description provided for @cashFrom.
  ///
  /// In en, this message translates to:
  /// **'Cash from passenger'**
  String get cashFrom;

  /// No description provided for @cashDue.
  ///
  /// In en, this message translates to:
  /// **'To collect'**
  String get cashDue;

  /// No description provided for @cashField.
  ///
  /// In en, this message translates to:
  /// **'Amount you received, LKR'**
  String get cashField;

  /// No description provided for @cashNow.
  ///
  /// In en, this message translates to:
  /// **'Received now'**
  String get cashNow;

  /// No description provided for @cashDone.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get cashDone;

  /// No description provided for @cashOpen.
  ///
  /// In en, this message translates to:
  /// **'Still to collect'**
  String get cashOpen;

  /// No description provided for @cashHelp.
  ///
  /// In en, this message translates to:
  /// **'The passenger gets a receipt by SMS. The company sees that you hold this money. Its commission is taken from the company\'s next payout.'**
  String get cashHelp;

  /// No description provided for @cashGot.
  ///
  /// In en, this message translates to:
  /// **'I received {amount}'**
  String cashGot(String amount);

  /// No description provided for @cashLater.
  ///
  /// In en, this message translates to:
  /// **'You can record cash when the trip has started.'**
  String get cashLater;

  /// No description provided for @errorCashMuch.
  ///
  /// In en, this message translates to:
  /// **'That is more than this passenger still has to pay.'**
  String get errorCashMuch;

  /// No description provided for @earnCash.
  ///
  /// In en, this message translates to:
  /// **'Cash you already have'**
  String get earnCash;

  /// No description provided for @earnCashOpen.
  ///
  /// In en, this message translates to:
  /// **'Cash not recorded yet'**
  String get earnCashOpen;

  /// No description provided for @boardAboard.
  ///
  /// In en, this message translates to:
  /// **'On board'**
  String get boardAboard;

  /// No description provided for @boardWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get boardWaiting;

  /// No description provided for @boardMissed.
  ///
  /// In en, this message translates to:
  /// **'Did not come'**
  String get boardMissed;

  /// No description provided for @boardCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} on board'**
  String boardCount(String count, String total);

  /// No description provided for @boardScan.
  ///
  /// In en, this message translates to:
  /// **'Scan ticket'**
  String get boardScan;

  /// No description provided for @boardHold.
  ///
  /// In en, this message translates to:
  /// **'Hold the passenger’s code inside the frame'**
  String get boardHold;

  /// No description provided for @boardType.
  ///
  /// In en, this message translates to:
  /// **'Type the ticket number instead'**
  String get boardType;

  /// No description provided for @boardNumber.
  ///
  /// In en, this message translates to:
  /// **'Ticket number'**
  String get boardNumber;

  /// No description provided for @boardCheck.
  ///
  /// In en, this message translates to:
  /// **'Check the ticket'**
  String get boardCheck;

  /// No description provided for @boardCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be used. Allow it in the settings of the phone, or type the number.'**
  String get boardCamera;

  /// No description provided for @boardLater.
  ///
  /// In en, this message translates to:
  /// **'You can check tickets once the trip has started.'**
  String get boardLater;

  /// No description provided for @boardOff.
  ///
  /// In en, this message translates to:
  /// **'Gets off at {place}.'**
  String boardOff(String place);

  /// No description provided for @boardPaid.
  ///
  /// In en, this message translates to:
  /// **'Fare paid online.'**
  String get boardPaid;

  /// No description provided for @boardCash.
  ///
  /// In en, this message translates to:
  /// **'Pays you in cash.'**
  String get boardCash;

  /// No description provided for @boardNext.
  ///
  /// In en, this message translates to:
  /// **'Scan the next ticket'**
  String get boardNext;

  /// No description provided for @boardBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the list'**
  String get boardBack;

  /// No description provided for @boardNo.
  ///
  /// In en, this message translates to:
  /// **'Do not board'**
  String get boardNo;

  /// No description provided for @boardUsed.
  ///
  /// In en, this message translates to:
  /// **'This ticket was already used at {time}. Ask the passenger to open their own ticket.'**
  String boardUsed(String time);

  /// No description provided for @boardOther.
  ///
  /// In en, this message translates to:
  /// **'This ticket is for another trip.'**
  String get boardOther;

  /// No description provided for @boardEnded.
  ///
  /// In en, this message translates to:
  /// **'This ticket is no longer valid. Ask the passenger to open the ticket in the app again.'**
  String get boardEnded;

  /// No description provided for @boardUnknown.
  ///
  /// In en, this message translates to:
  /// **'This is not one of our tickets.'**
  String get boardUnknown;

  /// No description provided for @boardAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get boardAgain;

  /// No description provided for @boardSomeone.
  ///
  /// In en, this message translates to:
  /// **'A passenger did not come'**
  String get boardSomeone;

  /// No description provided for @boardWho.
  ///
  /// In en, this message translates to:
  /// **'Who did not come?'**
  String get boardWho;

  /// No description provided for @boardMissedHelp.
  ///
  /// In en, this message translates to:
  /// **'The passenger gets a message. Who has paid gets nothing back. Who wanted to pay in cash pays nothing, and the company earns nothing for it.'**
  String get boardMissedHelp;

  /// No description provided for @boardNoneLeft.
  ///
  /// In en, this message translates to:
  /// **'Everybody is on board.'**
  String get boardNoneLeft;

  /// No description provided for @errorOnBoard.
  ///
  /// In en, this message translates to:
  /// **'Somebody of this booking is already on board.'**
  String get errorOnBoard;

  /// No description provided for @errorCashTaken.
  ///
  /// In en, this message translates to:
  /// **'Cash was already taken from this passenger.'**
  String get errorCashTaken;

  /// No description provided for @trackShow.
  ///
  /// In en, this message translates to:
  /// **'Follow the van'**
  String get trackShow;

  /// No description provided for @trackTitle.
  ///
  /// In en, this message translates to:
  /// **'Your van is on the way'**
  String get trackTitle;

  /// No description provided for @trackWaiting.
  ///
  /// In en, this message translates to:
  /// **'The trip has not started yet. The van appears here when the driver starts it.'**
  String get trackWaiting;

  /// No description provided for @trackNoPlace.
  ///
  /// In en, this message translates to:
  /// **'The trip has started. We are waiting for the location of the van.'**
  String get trackNoPlace;

  /// No description provided for @trackEnded.
  ///
  /// In en, this message translates to:
  /// **'This trip has ended.'**
  String get trackEnded;

  /// No description provided for @trackSeconds.
  ///
  /// In en, this message translates to:
  /// **'Updated {seconds} seconds ago'**
  String trackSeconds(String seconds);

  /// No description provided for @trackMinutes.
  ///
  /// In en, this message translates to:
  /// **'Updated {minutes} minutes ago'**
  String trackMinutes(String minutes);

  /// No description provided for @trackArrives.
  ///
  /// In en, this message translates to:
  /// **'Arrives in {place}'**
  String trackArrives(String place);

  /// No description provided for @trackLate.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min late'**
  String trackLate(String minutes);

  /// No description provided for @trackOnTime.
  ///
  /// In en, this message translates to:
  /// **'On time'**
  String get trackOnTime;

  /// No description provided for @trackEstimate.
  ///
  /// In en, this message translates to:
  /// **'An estimate from the timetable and where the van is now. The line is not the exact road.'**
  String get trackEstimate;

  /// No description provided for @trackMap.
  ///
  /// In en, this message translates to:
  /// **'Map of the route from {from} to {to}'**
  String trackMap(String from, String to);

  /// No description provided for @shareFamily.
  ///
  /// In en, this message translates to:
  /// **'Share my trip with family'**
  String get shareFamily;

  /// No description provided for @shareTripHelp.
  ///
  /// In en, this message translates to:
  /// **'Anybody with the link sees the van and its route until the trip ends. They do not see your name, phone or payment.'**
  String get shareTripHelp;

  /// No description provided for @shareTripStart.
  ///
  /// In en, this message translates to:
  /// **'Make a link'**
  String get shareTripStart;

  /// No description provided for @shareTripSend.
  ///
  /// In en, this message translates to:
  /// **'Send the link'**
  String get shareTripSend;

  /// No description provided for @shareTripCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the link'**
  String get shareTripCopy;

  /// No description provided for @shareTripCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get shareTripCopied;

  /// No description provided for @shareTripStop.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing'**
  String get shareTripStop;

  /// No description provided for @followGone.
  ///
  /// In en, this message translates to:
  /// **'This link does not work any more.'**
  String get followGone;

  /// No description provided for @followTitle.
  ///
  /// In en, this message translates to:
  /// **'A trip somebody shared with you'**
  String get followTitle;

  /// No description provided for @gpsTitle.
  ///
  /// In en, this message translates to:
  /// **'Share your location during this trip'**
  String get gpsTitle;

  /// No description provided for @gpsWhy.
  ///
  /// In en, this message translates to:
  /// **'Your passengers see where the van is.'**
  String get gpsWhy;

  /// No description provided for @gpsStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts when you start the trip'**
  String get gpsStarts;

  /// No description provided for @gpsStops.
  ///
  /// In en, this message translates to:
  /// **'Stops when you complete the trip'**
  String get gpsStops;

  /// No description provided for @gpsNever.
  ///
  /// In en, this message translates to:
  /// **'Never on between trips'**
  String get gpsNever;

  /// No description provided for @gpsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow and start the trip'**
  String get gpsAllow;

  /// No description provided for @gpsWithout.
  ///
  /// In en, this message translates to:
  /// **'Start without the location'**
  String get gpsWithout;

  /// No description provided for @gpsOn.
  ///
  /// In en, this message translates to:
  /// **'Sharing your location'**
  String get gpsOn;

  /// No description provided for @gpsOff.
  ///
  /// In en, this message translates to:
  /// **'Your passengers cannot see the van.'**
  String get gpsOff;

  /// No description provided for @gpsTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on the location'**
  String get gpsTurnOn;

  /// No description provided for @goDirections.
  ///
  /// In en, this message translates to:
  /// **'Open directions in maps'**
  String get goDirections;

  /// No description provided for @alertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get alertsTitle;

  /// No description provided for @alertsNew.
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String alertsNew(String count);

  /// No description provided for @alertsNone.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet. Here you see what happens with your trips.'**
  String get alertsNone;

  /// No description provided for @alertsUnread.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get alertsUnread;

  /// No description provided for @alertsNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get alertsNow;

  /// No description provided for @alertsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String alertsMinutes(String count);

  /// No description provided for @alertsHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String alertsHours(String count);

  /// No description provided for @alertsShort.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsShort;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpTitle;

  /// No description provided for @helpEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get helpEmergency;

  /// No description provided for @helpEmergencyHelp.
  ///
  /// In en, this message translates to:
  /// **'Call the police or an ambulance, and alert our team'**
  String get helpEmergencyHelp;

  /// No description provided for @helpPolice.
  ///
  /// In en, this message translates to:
  /// **'Call the police, 119'**
  String get helpPolice;

  /// No description provided for @helpAmbulance.
  ///
  /// In en, this message translates to:
  /// **'Call an ambulance, 1990'**
  String get helpAmbulance;

  /// No description provided for @helpAlertOnly.
  ///
  /// In en, this message translates to:
  /// **'Alert our team without a call'**
  String get helpAlertOnly;

  /// No description provided for @helpCallFirst.
  ///
  /// In en, this message translates to:
  /// **'In danger, always call first. Our team cannot replace the police or an ambulance.'**
  String get helpCallFirst;

  /// No description provided for @helpAlerted.
  ///
  /// In en, this message translates to:
  /// **'Our team has your alert.'**
  String get helpAlerted;

  /// No description provided for @helpAlertFailed.
  ///
  /// In en, this message translates to:
  /// **'Our team did not get your alert. Please call.'**
  String get helpAlertFailed;

  /// No description provided for @helpAbout.
  ///
  /// In en, this message translates to:
  /// **'What is it about?'**
  String get helpAbout;

  /// No description provided for @helpWrite.
  ///
  /// In en, this message translates to:
  /// **'Write to us'**
  String get helpWrite;

  /// No description provided for @helpYours.
  ///
  /// In en, this message translates to:
  /// **'Your messages'**
  String get helpYours;

  /// No description provided for @helpWhichTrip.
  ///
  /// In en, this message translates to:
  /// **'Which trip?'**
  String get helpWhichTrip;

  /// No description provided for @helpNoTrip.
  ///
  /// In en, this message translates to:
  /// **'None of my trips'**
  String get helpNoTrip;

  /// No description provided for @helpText.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get helpText;

  /// No description provided for @helpSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get helpSend;

  /// No description provided for @helpAnswer.
  ///
  /// In en, this message translates to:
  /// **'Write again'**
  String get helpAnswer;

  /// No description provided for @helpTeam.
  ///
  /// In en, this message translates to:
  /// **'Our team'**
  String get helpTeam;

  /// No description provided for @helpYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get helpYou;

  /// No description provided for @helpWaiting.
  ///
  /// In en, this message translates to:
  /// **'We will answer'**
  String get helpWaiting;

  /// No description provided for @helpAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get helpAnswered;

  /// No description provided for @helpClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get helpClosed;

  /// No description provided for @helpClosedHelp.
  ///
  /// In en, this message translates to:
  /// **'This conversation is closed. Write a new message if you need more help.'**
  String get helpClosedHelp;

  /// No description provided for @helpProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get helpProblem;

  /// No description provided for @helpProblemHelp.
  ///
  /// In en, this message translates to:
  /// **'Your company and our team are told at once.'**
  String get helpProblemHelp;

  /// No description provided for @helpMore.
  ///
  /// In en, this message translates to:
  /// **'Add something, if you can'**
  String get helpMore;

  /// No description provided for @helpGet.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get helpGet;

  /// No description provided for @topicEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get topicEmergency;

  /// No description provided for @topicBooking.
  ///
  /// In en, this message translates to:
  /// **'My booking'**
  String get topicBooking;

  /// No description provided for @topicPayment.
  ///
  /// In en, this message translates to:
  /// **'A payment or refund'**
  String get topicPayment;

  /// No description provided for @topicDriver.
  ///
  /// In en, this message translates to:
  /// **'A driver or vehicle'**
  String get topicDriver;

  /// No description provided for @topicLost.
  ///
  /// In en, this message translates to:
  /// **'Something I left in the van'**
  String get topicLost;

  /// No description provided for @topicOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get topicOther;

  /// No description provided for @topicBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Van broke down'**
  String get topicBreakdown;

  /// No description provided for @topicLate.
  ///
  /// In en, this message translates to:
  /// **'We will be late'**
  String get topicLate;

  /// No description provided for @topicMissed.
  ///
  /// In en, this message translates to:
  /// **'Passenger did not come'**
  String get topicMissed;

  /// No description provided for @topicRoad.
  ///
  /// In en, this message translates to:
  /// **'Road is closed'**
  String get topicRoad;

  /// No description provided for @topicCannotDrive.
  ///
  /// In en, this message translates to:
  /// **'I can’t drive this trip'**
  String get topicCannotDrive;

  /// No description provided for @errorTooManyOpen.
  ///
  /// In en, this message translates to:
  /// **'Please wait until we have answered your other messages.'**
  String get errorTooManyOpen;

  /// No description provided for @refundComplaint.
  ///
  /// In en, this message translates to:
  /// **'Decided after your complaint'**
  String get refundComplaint;

  /// No description provided for @refundTeam.
  ///
  /// In en, this message translates to:
  /// **'Our team cancelled the booking'**
  String get refundTeam;

  /// No description provided for @earnComplaints.
  ///
  /// In en, this message translates to:
  /// **'{amount} went back after a complaint'**
  String earnComplaints(String amount);

  /// No description provided for @vanRateTitle.
  ///
  /// In en, this message translates to:
  /// **'How was your trip?'**
  String get vanRateTitle;

  /// No description provided for @vanRateStars.
  ///
  /// In en, this message translates to:
  /// **'Stars'**
  String get vanRateStars;

  /// No description provided for @vanRateStar1.
  ///
  /// In en, this message translates to:
  /// **'Very bad'**
  String get vanRateStar1;

  /// No description provided for @vanRateStar2.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get vanRateStar2;

  /// No description provided for @vanRateStar3.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get vanRateStar3;

  /// No description provided for @vanRateStar4.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get vanRateStar4;

  /// No description provided for @vanRateStar5.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get vanRateStar5;

  /// No description provided for @vanRateGood.
  ///
  /// In en, this message translates to:
  /// **'What was good?'**
  String get vanRateGood;

  /// No description provided for @vanRateOnTime.
  ///
  /// In en, this message translates to:
  /// **'On time'**
  String get vanRateOnTime;

  /// No description provided for @vanRateCleanVan.
  ///
  /// In en, this message translates to:
  /// **'Clean van'**
  String get vanRateCleanVan;

  /// No description provided for @vanRateSafeDriving.
  ///
  /// In en, this message translates to:
  /// **'Safe driving'**
  String get vanRateSafeDriving;

  /// No description provided for @vanRateHelpfulDriver.
  ///
  /// In en, this message translates to:
  /// **'Helpful driver'**
  String get vanRateHelpfulDriver;

  /// No description provided for @vanRateMore.
  ///
  /// In en, this message translates to:
  /// **'Tell others more (optional)'**
  String get vanRateMore;

  /// No description provided for @vanRatePublic.
  ///
  /// In en, this message translates to:
  /// **'Everybody can read this with your first name. You cannot change it later.'**
  String get vanRatePublic;

  /// No description provided for @vanRateSend.
  ///
  /// In en, this message translates to:
  /// **'Send rating'**
  String get vanRateSend;

  /// No description provided for @vanRateThis.
  ///
  /// In en, this message translates to:
  /// **'Rate this trip'**
  String get vanRateThis;

  /// No description provided for @vanRateThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your rating.'**
  String get vanRateThanks;

  /// No description provided for @vanRateOver.
  ///
  /// In en, this message translates to:
  /// **'This trip can no longer be rated.'**
  String get vanRateOver;

  /// No description provided for @vanRateNotYet.
  ///
  /// In en, this message translates to:
  /// **'You can rate the trip when it is finished.'**
  String get vanRateNotYet;

  /// No description provided for @vanRateOf5.
  ///
  /// In en, this message translates to:
  /// **'{stars} of 5 stars'**
  String vanRateOf5(String stars);

  /// No description provided for @vanRateNew.
  ///
  /// In en, this message translates to:
  /// **'{company}, new owner'**
  String vanRateNew(String company);

  /// No description provided for @vanRateTrips.
  ///
  /// In en, this message translates to:
  /// **'Rating {average}, from {count} trips'**
  String vanRateTrips(String average, String count);

  /// No description provided for @vanRateTrip.
  ///
  /// In en, this message translates to:
  /// **'Rating {average}, from 1 trip'**
  String vanRateTrip(String average);

  /// No description provided for @vanRateSay.
  ///
  /// In en, this message translates to:
  /// **'What passengers say'**
  String get vanRateSay;

  /// No description provided for @vanRateNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody has rated this company yet.'**
  String get vanRateNone;

  /// No description provided for @vanRateSomebody.
  ///
  /// In en, this message translates to:
  /// **'A passenger'**
  String get vanRateSomebody;

  /// No description provided for @companyStep.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 3'**
  String companyStep(String step);

  /// No description provided for @companyNextVan.
  ///
  /// In en, this message translates to:
  /// **'Next: your van'**
  String get companyNextVan;

  /// No description provided for @companyNextBank.
  ///
  /// In en, this message translates to:
  /// **'Next: your bank account'**
  String get companyNextBank;

  /// No description provided for @companySee.
  ///
  /// In en, this message translates to:
  /// **'See my registration'**
  String get companySee;

  /// No description provided for @companyReady.
  ///
  /// In en, this message translates to:
  /// **'You can sell trips when your papers and van are approved. Payouts start when your bank account is approved.'**
  String get companyReady;

  /// No description provided for @companyMe.
  ///
  /// In en, this message translates to:
  /// **'{name} (you) drives this van'**
  String companyMe(String name);

  /// No description provided for @companyIDriveThis.
  ///
  /// In en, this message translates to:
  /// **'I drive this van'**
  String get companyIDriveThis;

  /// No description provided for @companyOnWebsite.
  ///
  /// In en, this message translates to:
  /// **'More drivers, seat layouts and daily services are on the company website.'**
  String get companyOnWebsite;

  /// No description provided for @companySell.
  ///
  /// In en, this message translates to:
  /// **'Sell a trip'**
  String get companySell;

  /// No description provided for @companyPutOnSale.
  ///
  /// In en, this message translates to:
  /// **'Put it on sale'**
  String get companyPutOnSale;

  /// No description provided for @companyOnSale.
  ///
  /// In en, this message translates to:
  /// **'The trip is on sale.'**
  String get companyOnSale;

  /// No description provided for @companySeatPays.
  ///
  /// In en, this message translates to:
  /// **'Passenger pays for a seat'**
  String get companySeatPays;

  /// No description provided for @companySeatGet.
  ///
  /// In en, this message translates to:
  /// **'You get for a seat'**
  String get companySeatGet;

  /// No description provided for @companyVanGet.
  ///
  /// In en, this message translates to:
  /// **'You get for the full van'**
  String get companyVanGet;

  /// No description provided for @companyNewHire.
  ///
  /// In en, this message translates to:
  /// **'New full van request'**
  String get companyNewHire;

  /// No description provided for @companyFew.
  ///
  /// In en, this message translates to:
  /// **'Only {sold} of {count} seats sold'**
  String companyFew(String sold, String count);

  /// No description provided for @companyRunOrMove.
  ///
  /// In en, this message translates to:
  /// **'Run it, or move the passengers'**
  String get companyRunOrMove;

  /// No description provided for @companyNoMinimum.
  ///
  /// In en, this message translates to:
  /// **'You can still run this trip. There is no minimum.'**
  String get companyNoMinimum;

  /// No description provided for @companyMoveSure.
  ///
  /// In en, this message translates to:
  /// **'Move these passengers now? This cannot be taken back.'**
  String get companyMoveSure;

  /// No description provided for @companyIfNeeded.
  ///
  /// In en, this message translates to:
  /// **'if your van needs it'**
  String get companyIfNeeded;

  /// No description provided for @genderTitle.
  ///
  /// In en, this message translates to:
  /// **'Woman or man?'**
  String get genderTitle;

  /// No description provided for @genderWoman.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get genderWoman;

  /// No description provided for @genderMan.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get genderMan;

  /// No description provided for @genderNone.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderNone;

  /// No description provided for @errorGender.
  ///
  /// In en, this message translates to:
  /// **'Choose one.'**
  String get errorGender;

  /// No description provided for @hireWomen.
  ///
  /// In en, this message translates to:
  /// **'How many are women (you can leave this empty)'**
  String get hireWomen;

  /// No description provided for @hireMen.
  ///
  /// In en, this message translates to:
  /// **'How many are men (you can leave this empty)'**
  String get hireMen;

  /// No description provided for @errorGroup.
  ///
  /// In en, this message translates to:
  /// **'Women and men together cannot be more than the passengers.'**
  String get errorGroup;

  /// No description provided for @privWomen.
  ///
  /// In en, this message translates to:
  /// **'Women'**
  String get privWomen;

  /// No description provided for @privMen.
  ///
  /// In en, this message translates to:
  /// **'Men'**
  String get privMen;

  /// No description provided for @privNotStated.
  ///
  /// In en, this message translates to:
  /// **'Not stated'**
  String get privNotStated;

  /// No description provided for @privSeats.
  ///
  /// In en, this message translates to:
  /// **'Booked seats'**
  String get privSeats;

  /// No description provided for @privBookings.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get privBookings;

  /// No description provided for @privHidden.
  ///
  /// In en, this message translates to:
  /// **'Not released yet'**
  String get privHidden;

  /// No description provided for @privWaits.
  ///
  /// In en, this message translates to:
  /// **'Names, phone numbers and places stay hidden until our team releases them.'**
  String get privWaits;

  /// No description provided for @privFrom.
  ///
  /// In en, this message translates to:
  /// **'You see names, phone numbers and places from {time}.'**
  String privFrom(String time);

  /// No description provided for @changeLink.
  ///
  /// In en, this message translates to:
  /// **'Move, hold or cancel'**
  String get changeLink;

  /// No description provided for @changeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change this booking'**
  String get changeTitle;

  /// No description provided for @changeMove.
  ///
  /// In en, this message translates to:
  /// **'Move my seats'**
  String get changeMove;

  /// No description provided for @changeMoveHelp.
  ///
  /// In en, this message translates to:
  /// **'Another date or another van with free seats'**
  String get changeMoveHelp;

  /// No description provided for @changeHold.
  ///
  /// In en, this message translates to:
  /// **'Hold my ticket'**
  String get changeHold;

  /// No description provided for @changeHoldHelp.
  ///
  /// In en, this message translates to:
  /// **'Get a token now and choose a new date later'**
  String get changeHoldHelp;

  /// No description provided for @changeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel and get a refund'**
  String get changeCancel;

  /// No description provided for @changeCancelHelp.
  ///
  /// In en, this message translates to:
  /// **'You get {percent}% back now'**
  String changeCancelHelp(String percent);

  /// No description provided for @changeMoveUntil.
  ///
  /// In en, this message translates to:
  /// **'You can move your seats until {time}.'**
  String changeMoveUntil(String time);

  /// No description provided for @changeHoldUntil.
  ///
  /// In en, this message translates to:
  /// **'You can hold the ticket until {time}.'**
  String changeHoldUntil(String time);

  /// No description provided for @changeEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended at {time}'**
  String changeEnded(String time);

  /// No description provided for @changeOff.
  ///
  /// In en, this message translates to:
  /// **'Not possible at the moment'**
  String get changeOff;

  /// No description provided for @changeDate.
  ///
  /// In en, this message translates to:
  /// **'New date'**
  String get changeDate;

  /// No description provided for @changeAnyDate.
  ///
  /// In en, this message translates to:
  /// **'Show all dates'**
  String get changeAnyDate;

  /// No description provided for @changeVans.
  ///
  /// In en, this message translates to:
  /// **'Vans with space for {count}'**
  String changeVans(String count);

  /// No description provided for @changeNone.
  ///
  /// In en, this message translates to:
  /// **'There is no van with enough free seats. Try another date.'**
  String get changeNone;

  /// No description provided for @changeNewPrice.
  ///
  /// In en, this message translates to:
  /// **'Seats on the new van: {count}'**
  String changeNewPrice(String count);

  /// No description provided for @changeTokenValue.
  ///
  /// In en, this message translates to:
  /// **'Value of your token'**
  String get changeTokenValue;

  /// No description provided for @changeGone.
  ///
  /// In en, this message translates to:
  /// **'Your old seats go back on sale and your old tickets stop working.'**
  String get changeGone;

  /// No description provided for @changeSeats.
  ///
  /// In en, this message translates to:
  /// **'Your seats are chosen for you. You see them on your new tickets.'**
  String get changeSeats;

  /// No description provided for @changeCap.
  ///
  /// In en, this message translates to:
  /// **'If you cancel the new booking later, you get at most {percent}% back.'**
  String changeCap(String percent);

  /// No description provided for @changeDo.
  ///
  /// In en, this message translates to:
  /// **'Move my seats'**
  String get changeDo;

  /// No description provided for @changePay.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount} and move'**
  String changePay(String amount);

  /// No description provided for @changeUse.
  ///
  /// In en, this message translates to:
  /// **'Book with my token'**
  String get changeUse;

  /// No description provided for @changeUsePay.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount} and book'**
  String changeUsePay(String amount);

  /// No description provided for @changeDone.
  ///
  /// In en, this message translates to:
  /// **'Your seats are moved'**
  String get changeDone;

  /// No description provided for @changeNew.
  ///
  /// In en, this message translates to:
  /// **'Your seats moved to booking {reference}.'**
  String changeNew(String reference);

  /// No description provided for @changeNewShow.
  ///
  /// In en, this message translates to:
  /// **'Show the new booking'**
  String get changeNewShow;

  /// No description provided for @changeCredit.
  ///
  /// In en, this message translates to:
  /// **'Already paid'**
  String get changeCredit;

  /// No description provided for @changeKeepOld.
  ///
  /// In en, this message translates to:
  /// **'Until you pay, your old seats stay yours.'**
  String get changeKeepOld;

  /// No description provided for @holdWhat.
  ///
  /// In en, this message translates to:
  /// **'What happens'**
  String get holdWhat;

  /// No description provided for @holdStep1.
  ///
  /// In en, this message translates to:
  /// **'You get a token number'**
  String get holdStep1;

  /// No description provided for @holdStep1Help.
  ///
  /// In en, this message translates to:
  /// **'Your seats go back on sale'**
  String get holdStep1Help;

  /// No description provided for @holdStep2.
  ///
  /// In en, this message translates to:
  /// **'You choose a new date later'**
  String get holdStep2;

  /// No description provided for @holdStep2Help.
  ///
  /// In en, this message translates to:
  /// **'Any van with free seats on this route'**
  String get holdStep2Help;

  /// No description provided for @holdStep3.
  ///
  /// In en, this message translates to:
  /// **'You enter the token'**
  String get holdStep3;

  /// No description provided for @holdStep3Help.
  ///
  /// In en, this message translates to:
  /// **'It pays for your seats'**
  String get holdStep3Help;

  /// No description provided for @holdTerms.
  ///
  /// In en, this message translates to:
  /// **'The token is valid for {months} months. If the new trip costs more, you pay the rest. If it costs less, we send the rest back.'**
  String holdTerms(String months);

  /// No description provided for @holdNumber.
  ///
  /// In en, this message translates to:
  /// **'Your token number'**
  String get holdNumber;

  /// No description provided for @holdCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the number'**
  String get holdCopy;

  /// No description provided for @holdCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get holdCopied;

  /// No description provided for @holdStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get holdStatus;

  /// No description provided for @holdHeld.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get holdHeld;

  /// No description provided for @holdUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get holdUsed;

  /// No description provided for @holdRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get holdRefunded;

  /// No description provided for @holdExpired.
  ///
  /// In en, this message translates to:
  /// **'Time is over'**
  String get holdExpired;

  /// No description provided for @holdUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get holdUntil;

  /// No description provided for @holdRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get holdRoute;

  /// No description provided for @holdSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get holdSeats;

  /// No description provided for @holdValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get holdValue;

  /// No description provided for @holdOnce.
  ///
  /// In en, this message translates to:
  /// **'We also send the number by SMS. It works once, and only with your account.'**
  String get holdOnce;

  /// No description provided for @holdChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a new date'**
  String get holdChoose;

  /// No description provided for @holdExpiredHelp.
  ///
  /// In en, this message translates to:
  /// **'Ask our team what is possible now.'**
  String get holdExpiredHelp;

  /// No description provided for @holdMine.
  ///
  /// In en, this message translates to:
  /// **'Held tickets'**
  String get holdMine;

  /// No description provided for @holdUseLink.
  ///
  /// In en, this message translates to:
  /// **'Use a ticket token'**
  String get holdUseLink;

  /// No description provided for @holdUseTitle.
  ///
  /// In en, this message translates to:
  /// **'Use my token'**
  String get holdUseTitle;

  /// No description provided for @holdEnter.
  ///
  /// In en, this message translates to:
  /// **'Token number'**
  String get holdEnter;

  /// No description provided for @holdFind.
  ///
  /// In en, this message translates to:
  /// **'Find vans'**
  String get holdFind;

  /// No description provided for @holdShow.
  ///
  /// In en, this message translates to:
  /// **'Show the token'**
  String get holdShow;

  /// No description provided for @refundDifference.
  ///
  /// In en, this message translates to:
  /// **'The new trip costs less'**
  String get refundDifference;

  /// No description provided for @refundToken.
  ///
  /// In en, this message translates to:
  /// **'The held ticket was paid out'**
  String get refundToken;

  /// No description provided for @errorChangeLate.
  ///
  /// In en, this message translates to:
  /// **'It is too late to move or hold this ticket.'**
  String get errorChangeLate;

  /// No description provided for @errorChangeOff.
  ///
  /// In en, this message translates to:
  /// **'This is not possible at the moment.'**
  String get errorChangeOff;

  /// No description provided for @errorChangePrice.
  ///
  /// In en, this message translates to:
  /// **'The price has changed. Look at it again.'**
  String get errorChangePrice;

  /// No description provided for @errorToken.
  ///
  /// In en, this message translates to:
  /// **'We do not find this token in your account.'**
  String get errorToken;

  /// No description provided for @errorTokenUsed.
  ///
  /// In en, this message translates to:
  /// **'This token was used already.'**
  String get errorTokenUsed;

  /// No description provided for @errorTokenOver.
  ///
  /// In en, this message translates to:
  /// **'This token is no longer valid.'**
  String get errorTokenOver;

  /// No description provided for @mineMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved'**
  String get mineMoved;

  /// No description provided for @nicNumber.
  ///
  /// In en, this message translates to:
  /// **'NIC number'**
  String get nicNumber;

  /// No description provided for @nicHelp.
  ///
  /// In en, this message translates to:
  /// **'You can leave this out. With this number our team can find your bookings when you call from another phone. We store it encrypted and show only the last characters.'**
  String get nicHelp;

  /// No description provided for @nicSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved, ending with {ending}'**
  String nicSaved(String ending);

  /// No description provided for @nicSave.
  ///
  /// In en, this message translates to:
  /// **'Save the NIC number'**
  String get nicSave;

  /// No description provided for @nicRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove the NIC number'**
  String get nicRemove;

  /// No description provided for @nicWrong.
  ///
  /// In en, this message translates to:
  /// **'This is not a number of a Sri Lankan identity card.'**
  String get nicWrong;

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

  /// No description provided for @tripSchedules.
  ///
  /// In en, this message translates to:
  /// **'Trip schedules'**
  String get tripSchedules;

  /// No description provided for @tripTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get tripTrips;

  /// No description provided for @tripReturnTrips.
  ///
  /// In en, this message translates to:
  /// **'Return trips'**
  String get tripReturnTrips;

  /// No description provided for @tripNew.
  ///
  /// In en, this message translates to:
  /// **'Create a return trip'**
  String get tripNew;

  /// No description provided for @tripWhere.
  ///
  /// In en, this message translates to:
  /// **'Where and when'**
  String get tripWhere;

  /// No description provided for @tripFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get tripFrom;

  /// No description provided for @tripTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get tripTo;

  /// No description provided for @tripDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get tripDate;

  /// No description provided for @tripLeaves.
  ///
  /// In en, this message translates to:
  /// **'Leaves at'**
  String get tripLeaves;

  /// No description provided for @tripArrives.
  ///
  /// In en, this message translates to:
  /// **'Arrives at'**
  String get tripArrives;

  /// No description provided for @tripEstimate.
  ///
  /// In en, this message translates to:
  /// **'Arrives about {time}. {distance} km by road. Enter a time if you know it better.'**
  String tripEstimate(String time, String distance);

  /// No description provided for @tripEditStops.
  ///
  /// In en, this message translates to:
  /// **'Edit stops'**
  String get tripEditStops;

  /// No description provided for @tripPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get tripPickup;

  /// No description provided for @tripDropoff.
  ///
  /// In en, this message translates to:
  /// **'Drop-off'**
  String get tripDropoff;

  /// No description provided for @tripPickupAt.
  ///
  /// In en, this message translates to:
  /// **'Pickup: {place}, {time}'**
  String tripPickupAt(String place, String time);

  /// No description provided for @tripDropoffAt.
  ///
  /// In en, this message translates to:
  /// **'Drop-off: {place}, {time}'**
  String tripDropoffAt(String place, String time);

  /// No description provided for @tripStopKind.
  ///
  /// In en, this message translates to:
  /// **'Passengers'**
  String get tripStopKind;

  /// No description provided for @tripPlace.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get tripPlace;

  /// No description provided for @tripTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get tripTime;

  /// No description provided for @tripAddPickup.
  ///
  /// In en, this message translates to:
  /// **'Add a pickup'**
  String get tripAddPickup;

  /// No description provided for @tripAddDropoff.
  ///
  /// In en, this message translates to:
  /// **'Add a drop-off'**
  String get tripAddDropoff;

  /// No description provided for @tripPlainStops.
  ///
  /// In en, this message translates to:
  /// **'Only start and end'**
  String get tripPlainStops;

  /// No description provided for @tripOwnStop.
  ///
  /// In en, this message translates to:
  /// **'Add your own stop, such as your office'**
  String get tripOwnStop;

  /// No description provided for @tripOwnStopName.
  ///
  /// In en, this message translates to:
  /// **'Name of the stop'**
  String get tripOwnStopName;

  /// No description provided for @tripOwnStopSave.
  ///
  /// In en, this message translates to:
  /// **'Save stop'**
  String get tripOwnStopSave;

  /// No description provided for @tripOwnStopSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. You can choose it as a place now.'**
  String get tripOwnStopSaved;

  /// No description provided for @tripSell.
  ///
  /// In en, this message translates to:
  /// **'Where do you want to sell it?'**
  String get tripSell;

  /// No description provided for @tripBoth.
  ///
  /// In en, this message translates to:
  /// **'Both sections'**
  String get tripBoth;

  /// No description provided for @tripBothHelp.
  ///
  /// In en, this message translates to:
  /// **'The first confirmed booking decides: seats or the full van'**
  String get tripBothHelp;

  /// No description provided for @tripSeatsOnly.
  ///
  /// In en, this message translates to:
  /// **'Seat Reservation only'**
  String get tripSeatsOnly;

  /// No description provided for @tripSeatsOnlyHelp.
  ///
  /// In en, this message translates to:
  /// **'Passengers share the van'**
  String get tripSeatsOnlyHelp;

  /// No description provided for @tripFullVan.
  ///
  /// In en, this message translates to:
  /// **'Full van'**
  String get tripFullVan;

  /// No description provided for @tripFullVanOnly.
  ///
  /// In en, this message translates to:
  /// **'Full Van Hire only'**
  String get tripFullVanOnly;

  /// No description provided for @tripFullVanHelp.
  ///
  /// In en, this message translates to:
  /// **'One group takes the van'**
  String get tripFullVanHelp;

  /// No description provided for @tripSeatPrice.
  ///
  /// In en, this message translates to:
  /// **'Price for a seat, LKR'**
  String get tripSeatPrice;

  /// No description provided for @tripVanPrice.
  ///
  /// In en, this message translates to:
  /// **'Price for the full van, LKR'**
  String get tripVanPrice;

  /// No description provided for @tripTransfers.
  ///
  /// In en, this message translates to:
  /// **'Passengers from other companies can be moved to this trip'**
  String get tripTransfers;

  /// No description provided for @tripNote.
  ///
  /// In en, this message translates to:
  /// **'Note for passengers'**
  String get tripNote;

  /// No description provided for @tripWhichVan.
  ///
  /// In en, this message translates to:
  /// **'Which van?'**
  String get tripWhichVan;

  /// No description provided for @tripTimesFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose the places, the date and the time first.'**
  String get tripTimesFirst;

  /// No description provided for @tripVanSeats.
  ///
  /// In en, this message translates to:
  /// **'{vehicle}, {count} seats'**
  String tripVanSeats(String vehicle, String count);

  /// No description provided for @tripDriverFree.
  ///
  /// In en, this message translates to:
  /// **'Driver: {name}, free at that time'**
  String tripDriverFree(String name);

  /// No description provided for @tripVanNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Not approved yet, or not in use'**
  String get tripVanNotApproved;

  /// No description provided for @tripVanPapers.
  ///
  /// In en, this message translates to:
  /// **'A paper ends before the trip does'**
  String get tripVanPapers;

  /// No description provided for @tripDriverNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Not approved yet'**
  String get tripDriverNotApproved;

  /// No description provided for @tripDriverLicence.
  ///
  /// In en, this message translates to:
  /// **'The licence ends before the trip does'**
  String get tripDriverLicence;

  /// No description provided for @tripBusy.
  ///
  /// In en, this message translates to:
  /// **'Has another trip at that time'**
  String get tripBusy;

  /// No description provided for @tripPreview.
  ///
  /// In en, this message translates to:
  /// **'What passengers see'**
  String get tripPreview;

  /// No description provided for @tripSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get tripSeats;

  /// No description provided for @tripSeat.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get tripSeat;

  /// No description provided for @tripIfAll.
  ///
  /// In en, this message translates to:
  /// **'If all seats sell'**
  String get tripIfAll;

  /// No description provided for @tripIfVan.
  ///
  /// In en, this message translates to:
  /// **'If the van is hired'**
  String get tripIfVan;

  /// No description provided for @tripCommission.
  ///
  /// In en, this message translates to:
  /// **'Our commission, {percent}%'**
  String tripCommission(String percent);

  /// No description provided for @tripYouGet.
  ///
  /// In en, this message translates to:
  /// **'You get'**
  String get tripYouGet;

  /// No description provided for @tripPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish trip'**
  String get tripPublish;

  /// No description provided for @tripSave.
  ///
  /// In en, this message translates to:
  /// **'Save for later'**
  String get tripSave;

  /// No description provided for @tripSavedOnly.
  ///
  /// In en, this message translates to:
  /// **'The trip is saved as a draft, but it is not on sale.'**
  String get tripSavedOnly;

  /// No description provided for @tripComing.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get tripComing;

  /// No description provided for @tripOnRoad.
  ///
  /// In en, this message translates to:
  /// **'On the road'**
  String get tripOnRoad;

  /// No description provided for @tripFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get tripFinished;

  /// No description provided for @tripCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get tripCancelled;

  /// No description provided for @tripPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get tripPaused;

  /// No description provided for @tripDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get tripDraft;

  /// No description provided for @tripSoldOut.
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get tripSoldOut;

  /// No description provided for @tripNone.
  ///
  /// In en, this message translates to:
  /// **'No trips here.'**
  String get tripNone;

  /// No description provided for @tripLeavesColumn.
  ///
  /// In en, this message translates to:
  /// **'Leaves'**
  String get tripLeavesColumn;

  /// No description provided for @tripRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get tripRoute;

  /// No description provided for @tripSeatsSold.
  ///
  /// In en, this message translates to:
  /// **'Seats sold'**
  String get tripSeatsSold;

  /// No description provided for @tripSold.
  ///
  /// In en, this message translates to:
  /// **'{sold} of {count}'**
  String tripSold(String sold, String count);

  /// No description provided for @tripType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get tripType;

  /// No description provided for @tripNext.
  ///
  /// In en, this message translates to:
  /// **'Next trips'**
  String get tripNext;

  /// No description provided for @tripAll.
  ///
  /// In en, this message translates to:
  /// **'All trips'**
  String get tripAll;

  /// No description provided for @tripEmpty.
  ///
  /// In en, this message translates to:
  /// **'Returning empty?'**
  String get tripEmpty;

  /// No description provided for @tripEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Publish the way back and sell the seats.'**
  String get tripEmptyHelp;

  /// No description provided for @tripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get tripDetails;

  /// No description provided for @tripReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get tripReference;

  /// No description provided for @tripStops.
  ///
  /// In en, this message translates to:
  /// **'Stops'**
  String get tripStops;

  /// No description provided for @tripDraftHelp.
  ///
  /// In en, this message translates to:
  /// **'Nobody sees this trip yet, and the van is not reserved.'**
  String get tripDraftHelp;

  /// No description provided for @tripContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue and publish'**
  String get tripContinue;

  /// No description provided for @tripChange.
  ///
  /// In en, this message translates to:
  /// **'Change this trip'**
  String get tripChange;

  /// No description provided for @tripUnpublish.
  ///
  /// In en, this message translates to:
  /// **'Take off sale and change'**
  String get tripUnpublish;

  /// No description provided for @tripCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel trip'**
  String get tripCancel;

  /// No description provided for @tripCancelSure.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip for good?'**
  String get tripCancelSure;

  /// No description provided for @tripReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get tripReason;

  /// No description provided for @tripOtherDriver.
  ///
  /// In en, this message translates to:
  /// **'Another driver'**
  String get tripOtherDriver;

  /// No description provided for @tripReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace driver'**
  String get tripReplace;

  /// No description provided for @tripReplaceHelp.
  ///
  /// In en, this message translates to:
  /// **'Both drivers get a message.'**
  String get tripReplaceHelp;

  /// No description provided for @tripSchedulesFrom.
  ///
  /// In en, this message translates to:
  /// **'Trip schedules, {from} to {until}'**
  String tripSchedulesFrom(String from, String until);

  /// No description provided for @tripScheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Each van has its own schedule'**
  String get tripScheduleTitle;

  /// No description provided for @tripScheduleRules.
  ///
  /// In en, this message translates to:
  /// **'What the schedule checks'**
  String get tripScheduleRules;

  /// No description provided for @tripScheduleRulesHelp.
  ///
  /// In en, this message translates to:
  /// **'Two vans can be on the road at the same time. One van, or one driver, cannot have two trips that overlap.'**
  String get tripScheduleRulesHelp;

  /// No description provided for @tripVanAndDriver.
  ///
  /// In en, this message translates to:
  /// **'Van and driver'**
  String get tripVanAndDriver;

  /// No description provided for @tripNotOnSale.
  ///
  /// In en, this message translates to:
  /// **'Not on sale'**
  String get tripNotOnSale;

  /// No description provided for @tripDayOff.
  ///
  /// In en, this message translates to:
  /// **'Day off'**
  String get tripDayOff;

  /// No description provided for @tripFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get tripFree;

  /// No description provided for @ownBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get ownBack;

  /// No description provided for @errorLeaveTrip.
  ///
  /// In en, this message translates to:
  /// **'The driver has a trip on these days. Give it to another driver first.'**
  String get errorLeaveTrip;

  /// No description provided for @errorAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount, for example 4500.'**
  String get errorAmount;

  /// No description provided for @errorTripVanBusy.
  ///
  /// In en, this message translates to:
  /// **'This van has another trip at that time.'**
  String get errorTripVanBusy;

  /// No description provided for @errorTripDriverBusy.
  ///
  /// In en, this message translates to:
  /// **'This driver has another trip at that time.'**
  String get errorTripDriverBusy;

  /// No description provided for @errorTripDriver.
  ///
  /// In en, this message translates to:
  /// **'Choose an approved driver who is free at that time.'**
  String get errorTripDriver;

  /// No description provided for @errorTripVan.
  ///
  /// In en, this message translates to:
  /// **'This van is not approved, or a paper ends before the trip does.'**
  String get errorTripVan;

  /// No description provided for @errorTripCompany.
  ///
  /// In en, this message translates to:
  /// **'Your company must be approved before it can sell trips.'**
  String get errorTripCompany;

  /// No description provided for @errorTripTimes.
  ///
  /// In en, this message translates to:
  /// **'A trip starts in the future, at most 180 days ahead, and takes at most 36 hours.'**
  String get errorTripTimes;

  /// No description provided for @errorTripStops.
  ///
  /// In en, this message translates to:
  /// **'Check the stops. The first is a pickup, the last a drop-off, all times are within the trip, and each place comes once.'**
  String get errorTripStops;

  /// No description provided for @errorTripChanged.
  ///
  /// In en, this message translates to:
  /// **'This trip has changed. Load the page again.'**
  String get errorTripChanged;

  /// No description provided for @errorTripPassengers.
  ///
  /// In en, this message translates to:
  /// **'Passengers have booked this trip, so it cannot be changed. You can cancel it, and they get the whole price back.'**
  String get errorTripPassengers;

  /// No description provided for @errorTripSamePlace.
  ///
  /// In en, this message translates to:
  /// **'Choose two different places.'**
  String get errorTripSamePlace;

  /// No description provided for @errorTripPlace.
  ///
  /// In en, this message translates to:
  /// **'One of the places cannot be used any more.'**
  String get errorTripPlace;

  /// No description provided for @errorTripStopExists.
  ///
  /// In en, this message translates to:
  /// **'You have a stop with this name in this town already.'**
  String get errorTripStopExists;

  /// No description provided for @errorTripStopTown.
  ///
  /// In en, this message translates to:
  /// **'Choose a town for the stop.'**
  String get errorTripStopTown;

  /// No description provided for @errorTripChooseVan.
  ///
  /// In en, this message translates to:
  /// **'Choose a van.'**
  String get errorTripChooseVan;

  /// No description provided for @errorTripIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Something is still missing. Check the marked fields.'**
  String get errorTripIncomplete;

  /// No description provided for @serviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily services'**
  String get serviceTitle;

  /// No description provided for @serviceAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a daily service'**
  String get serviceAdd;

  /// No description provided for @serviceNew.
  ///
  /// In en, this message translates to:
  /// **'New daily service'**
  String get serviceNew;

  /// No description provided for @serviceNone.
  ///
  /// In en, this message translates to:
  /// **'You have no daily service yet. Add one if a van drives the same route again and again.'**
  String get serviceNone;

  /// No description provided for @serviceName.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}, {time}'**
  String serviceName(String from, String to, String time);

  /// No description provided for @serviceRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get serviceRunning;

  /// No description provided for @serviceRunsOn.
  ///
  /// In en, this message translates to:
  /// **'Runs on: {days}'**
  String serviceRunsOn(String days);

  /// No description provided for @serviceEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get serviceEveryDay;

  /// No description provided for @serviceDaysAWeek.
  ///
  /// In en, this message translates to:
  /// **'{count} days a week'**
  String serviceDaysAWeek(String count);

  /// No description provided for @serviceFirstDay.
  ///
  /// In en, this message translates to:
  /// **'First day'**
  String get serviceFirstDay;

  /// No description provided for @serviceLastDay.
  ///
  /// In en, this message translates to:
  /// **'Last day (if there is one)'**
  String get serviceLastDay;

  /// No description provided for @serviceUsualVan.
  ///
  /// In en, this message translates to:
  /// **'Usual vehicle'**
  String get serviceUsualVan;

  /// No description provided for @serviceTransfers.
  ///
  /// In en, this message translates to:
  /// **'Passengers from other companies can be moved to these trips'**
  String get serviceTransfers;

  /// No description provided for @serviceDriverNote.
  ///
  /// In en, this message translates to:
  /// **'The main driver of the van drives. When that driver is not free, a backup driver takes the day.'**
  String get serviceDriverNote;

  /// No description provided for @serviceChangeNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to days with no bookings. Booked days stay as they are.'**
  String get serviceChangeNote;

  /// No description provided for @serviceStart.
  ///
  /// In en, this message translates to:
  /// **'Start the service'**
  String get serviceStart;

  /// No description provided for @serviceSave.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get serviceSave;

  /// No description provided for @serviceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. The next days follow the new plan.'**
  String get serviceSaved;

  /// No description provided for @servicePause.
  ///
  /// In en, this message translates to:
  /// **'Pause the service'**
  String get servicePause;

  /// No description provided for @serviceResume.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get serviceResume;

  /// No description provided for @serviceNextDays.
  ///
  /// In en, this message translates to:
  /// **'Next days'**
  String get serviceNextDays;

  /// No description provided for @serviceNoDays.
  ///
  /// In en, this message translates to:
  /// **'No days on sale.'**
  String get serviceNoDays;

  /// No description provided for @serviceDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get serviceDay;

  /// No description provided for @serviceState.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get serviceState;

  /// No description provided for @serviceOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get serviceOpen;

  /// No description provided for @serviceAsBefore.
  ///
  /// In en, this message translates to:
  /// **'As before the change'**
  String get serviceAsBefore;

  /// No description provided for @serviceVanBusy.
  ///
  /// In en, this message translates to:
  /// **'The van has another trip'**
  String get serviceVanBusy;

  /// No description provided for @serviceNoDriver.
  ///
  /// In en, this message translates to:
  /// **'No driver of this van is free'**
  String get serviceNoDriver;

  /// No description provided for @serviceAllDays.
  ///
  /// In en, this message translates to:
  /// **'All {count} days'**
  String serviceAllDays(String count);

  /// No description provided for @serviceFewerDays.
  ///
  /// In en, this message translates to:
  /// **'Fewer days'**
  String get serviceFewerDays;

  /// No description provided for @serviceTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try the missing days again'**
  String get serviceTryAgain;

  /// No description provided for @errorServiceDays.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one day of the week.'**
  String get errorServiceDays;

  /// No description provided for @errorServiceDates.
  ///
  /// In en, this message translates to:
  /// **'The last day cannot be in the past or before the first day.'**
  String get errorServiceDates;

  /// No description provided for @errorServiceDayFixed.
  ///
  /// In en, this message translates to:
  /// **'A trip of a daily service stays on its day. Choose a time on the same day.'**
  String get errorServiceDayFixed;

  /// No description provided for @leadTitle.
  ///
  /// In en, this message translates to:
  /// **'Full van hire'**
  String get leadTitle;

  /// No description provided for @leadRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get leadRequests;

  /// No description provided for @leadNone.
  ///
  /// In en, this message translates to:
  /// **'No open requests that your vans could drive. New ones appear here.'**
  String get leadNone;

  /// No description provided for @leadAnswerBy.
  ///
  /// In en, this message translates to:
  /// **'Answer by {time}'**
  String leadAnswerBy(String time);

  /// No description provided for @leadWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get leadWhen;

  /// No description provided for @leadBags.
  ///
  /// In en, this message translates to:
  /// **'Large bags: {count}'**
  String leadBags(String count);

  /// No description provided for @leadWants.
  ///
  /// In en, this message translates to:
  /// **'Wants'**
  String get leadWants;

  /// No description provided for @leadDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get leadDistance;

  /// No description provided for @leadKm.
  ///
  /// In en, this message translates to:
  /// **'About {count} km'**
  String leadKm(String count);

  /// No description provided for @leadYourPrice.
  ///
  /// In en, this message translates to:
  /// **'Your price'**
  String get leadYourPrice;

  /// No description provided for @leadPrice.
  ///
  /// In en, this message translates to:
  /// **'Price for the trip, LKR'**
  String get leadPrice;

  /// No description provided for @leadWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting included, hours'**
  String get leadWaiting;

  /// No description provided for @leadExtraHour.
  ///
  /// In en, this message translates to:
  /// **'Each extra hour, LKR'**
  String get leadExtraHour;

  /// No description provided for @leadGivesWay.
  ///
  /// In en, this message translates to:
  /// **'This van also sells seats: {trip}, {time}.'**
  String leadGivesWay(String trip, String time);

  /// No description provided for @leadGivesWayHelp.
  ///
  /// In en, this message translates to:
  /// **'Nobody has booked yet. That seat trip pauses while this customer pays, and is removed when the hire is confirmed.'**
  String get leadGivesWayHelp;

  /// No description provided for @leadFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel included'**
  String get leadFuel;

  /// No description provided for @leadTolls.
  ///
  /// In en, this message translates to:
  /// **'Tolls included'**
  String get leadTolls;

  /// No description provided for @leadParking.
  ///
  /// In en, this message translates to:
  /// **'Parking included'**
  String get leadParking;

  /// No description provided for @leadSend.
  ///
  /// In en, this message translates to:
  /// **'Send price'**
  String get leadSend;

  /// No description provided for @leadDismiss.
  ///
  /// In en, this message translates to:
  /// **'Not interested'**
  String get leadDismiss;

  /// No description provided for @leadNoVan.
  ///
  /// In en, this message translates to:
  /// **'None of your vans and drivers is free for this trip.'**
  String get leadNoVan;

  /// No description provided for @leadSent.
  ///
  /// In en, this message translates to:
  /// **'Price sent. The customer can accept it until {time}.'**
  String leadSent(String time);

  /// No description provided for @leadPaying.
  ///
  /// In en, this message translates to:
  /// **'The customer accepted your price and is paying.'**
  String get leadPaying;

  /// No description provided for @leadWon.
  ///
  /// In en, this message translates to:
  /// **'The customer hired your van. The trip is in your list of trips.'**
  String get leadWon;

  /// No description provided for @leadLost.
  ///
  /// In en, this message translates to:
  /// **'The customer did not take this price.'**
  String get leadLost;

  /// No description provided for @leadWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Take the price back'**
  String get leadWithdraw;

  /// No description provided for @leadPillSent.
  ///
  /// In en, this message translates to:
  /// **'Price sent'**
  String get leadPillSent;

  /// No description provided for @leadPillPaying.
  ///
  /// In en, this message translates to:
  /// **'Being paid'**
  String get leadPillPaying;

  /// No description provided for @leadPillWon.
  ///
  /// In en, this message translates to:
  /// **'Hired'**
  String get leadPillWon;

  /// No description provided for @leadPillLost.
  ///
  /// In en, this message translates to:
  /// **'Not taken'**
  String get leadPillLost;

  /// No description provided for @errorLeadAnswered.
  ///
  /// In en, this message translates to:
  /// **'You have already sent a price for this trip.'**
  String get errorLeadAnswered;

  /// No description provided for @errorLeadTaken.
  ///
  /// In en, this message translates to:
  /// **'The customer is paying this price, so it cannot be taken back.'**
  String get errorLeadTaken;

  /// No description provided for @errorLeadWaiting.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 0 to 12.'**
  String get errorLeadWaiting;

  /// No description provided for @extraWhat.
  ///
  /// In en, this message translates to:
  /// **'What is it for?'**
  String get extraWhat;

  /// No description provided for @extraAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount, LKR'**
  String get extraAmount;

  /// No description provided for @extraNote.
  ///
  /// In en, this message translates to:
  /// **'Short note for the passenger'**
  String get extraNote;

  /// No description provided for @extraMust.
  ///
  /// In en, this message translates to:
  /// **'The passenger must approve it. They pay in the app.'**
  String get extraMust;

  /// No description provided for @extraSend.
  ///
  /// In en, this message translates to:
  /// **'Send to the passenger'**
  String get extraSend;

  /// No description provided for @extraBack.
  ///
  /// In en, this message translates to:
  /// **'Take back'**
  String get extraBack;

  /// No description provided for @extraAsked.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the passenger'**
  String get extraAsked;

  /// No description provided for @errorExtraInput.
  ///
  /// In en, this message translates to:
  /// **'Choose what it is for and enter an amount and a short note.'**
  String get errorExtraInput;

  /// No description provided for @errorExtraLate.
  ///
  /// In en, this message translates to:
  /// **'Extra charges can be sent until one day after the arrival.'**
  String get errorExtraLate;

  /// No description provided for @errorExtraMany.
  ///
  /// In en, this message translates to:
  /// **'Wait until the passenger has answered the other charges.'**
  String get errorExtraMany;

  /// No description provided for @extraMost.
  ///
  /// In en, this message translates to:
  /// **'{kind}, at most {amount}'**
  String extraMost(String kind, String amount);

  /// No description provided for @errorExtraOff.
  ///
  /// In en, this message translates to:
  /// **'Extra charges are switched off at the moment.'**
  String get errorExtraOff;

  /// No description provided for @errorExtraKind.
  ///
  /// In en, this message translates to:
  /// **'This kind of extra charge is not allowed.'**
  String get errorExtraKind;

  /// No description provided for @errorExtraHigh.
  ///
  /// In en, this message translates to:
  /// **'The amount is higher than allowed for this kind.'**
  String get errorExtraHigh;

  /// No description provided for @moveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move passengers to another van'**
  String get moveTitle;

  /// No description provided for @moveFrom.
  ///
  /// In en, this message translates to:
  /// **'Move passengers from {company}'**
  String moveFrom(String company);

  /// No description provided for @moveWhich.
  ///
  /// In en, this message translates to:
  /// **'Which van do they move to?'**
  String get moveWhich;

  /// No description provided for @moveTarget.
  ///
  /// In en, this message translates to:
  /// **'Leaves {time}. Sold: {sold} of {seats}. Free: {free}.'**
  String moveTarget(String time, String sold, String seats, String free);

  /// No description provided for @moveNotPossible.
  ///
  /// In en, this message translates to:
  /// **'{company} cannot be chosen. Its free seats ({free}) do not fit your passengers ({count}).'**
  String moveNotPossible(String company, String free, String count);

  /// No description provided for @moveWho.
  ///
  /// In en, this message translates to:
  /// **'Passengers who move'**
  String get moveWho;

  /// No description provided for @moveBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get moveBooking;

  /// No description provided for @moveSeatNow.
  ///
  /// In en, this message translates to:
  /// **'Seat now'**
  String get moveSeatNow;

  /// No description provided for @moveSeatNew.
  ///
  /// In en, this message translates to:
  /// **'New seat'**
  String get moveSeatNew;

  /// No description provided for @moveFew.
  ///
  /// In en, this message translates to:
  /// **'Few seats sold'**
  String get moveFew;

  /// No description provided for @moveMinimum.
  ///
  /// In en, this message translates to:
  /// **'Smallest number to run'**
  String get moveMinimum;

  /// No description provided for @moveUntil.
  ///
  /// In en, this message translates to:
  /// **'You can move them until'**
  String get moveUntil;

  /// No description provided for @moveUntilHelp.
  ///
  /// In en, this message translates to:
  /// **'That is {hours} hours before this trip leaves.'**
  String moveUntilHelp(String hours);

  /// No description provided for @moveHappens.
  ///
  /// In en, this message translates to:
  /// **'What happens'**
  String get moveHappens;

  /// No description provided for @moveWith.
  ///
  /// In en, this message translates to:
  /// **'They travel with'**
  String get moveWith;

  /// No description provided for @moveExtra.
  ///
  /// In en, this message translates to:
  /// **'Customers pay extra'**
  String get moveExtra;

  /// No description provided for @moveGetMoved.
  ///
  /// In en, this message translates to:
  /// **'You get if you move them'**
  String get moveGetMoved;

  /// No description provided for @moveGetRuns.
  ///
  /// In en, this message translates to:
  /// **'You get if the trip runs'**
  String get moveGetRuns;

  /// No description provided for @moveTell.
  ///
  /// In en, this message translates to:
  /// **'They get the new seats at once, with a message and a new ticket. They pay nothing more.'**
  String get moveTell;

  /// No description provided for @moveTellBoth.
  ///
  /// In en, this message translates to:
  /// **'Until {time} each passenger can choose another trip, or refuse and get a refund.'**
  String moveTellBoth(String time);

  /// No description provided for @moveTellRefuse.
  ///
  /// In en, this message translates to:
  /// **'Until {time} each passenger can refuse and get a refund.'**
  String moveTellRefuse(String time);

  /// No description provided for @moveTellOther.
  ///
  /// In en, this message translates to:
  /// **'Until {time} each passenger can choose another trip.'**
  String moveTellOther(String time);

  /// No description provided for @moveSilentTravel.
  ///
  /// In en, this message translates to:
  /// **'No answer means they travel.'**
  String get moveSilentTravel;

  /// No description provided for @moveSilentRefund.
  ///
  /// In en, this message translates to:
  /// **'No answer means they get a refund.'**
  String get moveSilentRefund;

  /// No description provided for @moveButton.
  ///
  /// In en, this message translates to:
  /// **'Move passengers: {count}'**
  String moveButton(String count);

  /// No description provided for @moveRun.
  ///
  /// In en, this message translates to:
  /// **'Run the trip as planned'**
  String get moveRun;

  /// No description provided for @moveLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave the trip as it is'**
  String get moveLeave;

  /// No description provided for @moveDone.
  ///
  /// In en, this message translates to:
  /// **'The passengers have seats in the other van and new tickets.'**
  String get moveDone;

  /// No description provided for @moveOpen.
  ///
  /// In en, this message translates to:
  /// **'Not answered yet: {count}'**
  String moveOpen(String count);

  /// No description provided for @moveAnswers.
  ///
  /// In en, this message translates to:
  /// **'Answers'**
  String get moveAnswers;

  /// No description provided for @moveBefore.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get moveBefore;

  /// No description provided for @moveNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get moveNow;

  /// No description provided for @moveAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get moveAnswer;

  /// No description provided for @moveCompanySeat.
  ///
  /// In en, this message translates to:
  /// **'{company}, seat {seat}'**
  String moveCompanySeat(String company, String seat);

  /// No description provided for @moveAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get moveAccepted;

  /// No description provided for @moveCanRefuse.
  ///
  /// In en, this message translates to:
  /// **'Can answer until {time}'**
  String moveCanRefuse(String time);

  /// No description provided for @moveChoseOther.
  ///
  /// In en, this message translates to:
  /// **'Chose another trip'**
  String get moveChoseOther;

  /// No description provided for @moveRefused.
  ///
  /// In en, this message translates to:
  /// **'Refused, gets a refund'**
  String get moveRefused;

  /// No description provided for @moveNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get moveNoAnswer;

  /// No description provided for @moveRules.
  ///
  /// In en, this message translates to:
  /// **'What each answer does'**
  String get moveRules;

  /// No description provided for @moveYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get moveYes;

  /// No description provided for @moveTravels.
  ///
  /// In en, this message translates to:
  /// **'Travels in the new van'**
  String get moveTravels;

  /// No description provided for @moveOther.
  ///
  /// In en, this message translates to:
  /// **'Another trip'**
  String get moveOther;

  /// No description provided for @moveOtherMeans.
  ///
  /// In en, this message translates to:
  /// **'Same route and date, no extra cost'**
  String get moveOtherMeans;

  /// No description provided for @moveRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get moveRefund;

  /// No description provided for @moveRefundMeans.
  ///
  /// In en, this message translates to:
  /// **'{percent}% back'**
  String moveRefundMeans(String percent);

  /// No description provided for @moveClosed.
  ///
  /// In en, this message translates to:
  /// **'This trip is closed. Its van and driver are free again.'**
  String get moveClosed;

  /// No description provided for @moveOff.
  ///
  /// In en, this message translates to:
  /// **'Moving passengers is not switched on yet.'**
  String get moveOff;

  /// No description provided for @moveNotOnSale.
  ///
  /// In en, this message translates to:
  /// **'This trip is not on sale, so nobody can be moved.'**
  String get moveNotOnSale;

  /// No description provided for @moveNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody has booked a seat on this trip.'**
  String get moveNobody;

  /// No description provided for @moveTooLate.
  ///
  /// In en, this message translates to:
  /// **'It is too late to move the passengers of this trip.'**
  String get moveTooLate;

  /// No description provided for @moveNoTrip.
  ///
  /// In en, this message translates to:
  /// **'No other van on this route and day has enough free seats.'**
  String get moveNoTrip;

  /// No description provided for @moveGetsOn.
  ///
  /// In en, this message translates to:
  /// **'Gets on'**
  String get moveGetsOn;

  /// No description provided for @moveYouReceive.
  ///
  /// In en, this message translates to:
  /// **'You receive'**
  String get moveYouReceive;

  /// No description provided for @moveMovedHere.
  ///
  /// In en, this message translates to:
  /// **'Moved here'**
  String get moveMovedHere;

  /// No description provided for @moveReceiveHelp.
  ///
  /// In en, this message translates to:
  /// **'For a moved passenger you get your own seat price, or what is left after the first commission if that is less. We never take commission twice.'**
  String get moveReceiveHelp;

  /// No description provided for @tripCancelRefund.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip for good? Passengers: {count}. They all get the whole price back, and you earn nothing from this trip.'**
  String tripCancelRefund(String count);

  /// No description provided for @tripRun.
  ///
  /// In en, this message translates to:
  /// **'Start and finish'**
  String get tripRun;

  /// No description provided for @tripRunHelp.
  ///
  /// In en, this message translates to:
  /// **'The driver does this in the driver app. You can do it here if the driver cannot. You are paid only for finished trips.'**
  String get tripRunHelp;

  /// No description provided for @tripStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get tripStarted;

  /// No description provided for @tripEnded.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get tripEnded;

  /// No description provided for @tripNotFinished.
  ///
  /// In en, this message translates to:
  /// **'Not finished yet'**
  String get tripNotFinished;

  /// No description provided for @earnDownload.
  ///
  /// In en, this message translates to:
  /// **'Download report'**
  String get earnDownload;

  /// No description provided for @earnBankLink.
  ///
  /// In en, this message translates to:
  /// **'Go to my bank account'**
  String get earnBankLink;

  /// No description provided for @earnBankChange.
  ///
  /// In en, this message translates to:
  /// **'Change account'**
  String get earnBankChange;

  /// No description provided for @earnReturnedHelp.
  ///
  /// In en, this message translates to:
  /// **'The bank sent this money back. Please check your bank account. We send it again after that.'**
  String get earnReturnedHelp;

  /// No description provided for @cashPill.
  ///
  /// In en, this message translates to:
  /// **'Pays cash'**
  String get cashPill;

  /// No description provided for @cashTaken.
  ///
  /// In en, this message translates to:
  /// **'Taken by'**
  String get cashTaken;

  /// No description provided for @cashRecord.
  ///
  /// In en, this message translates to:
  /// **'Record cash'**
  String get cashRecord;

  /// No description provided for @cashRecordHelp.
  ///
  /// In en, this message translates to:
  /// **'Your driver records cash in the driver app. Record it here only if that was not possible.'**
  String get cashRecordHelp;

  /// No description provided for @cashCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get cashCorrect;

  /// No description provided for @cashCorrectHelp.
  ///
  /// In en, this message translates to:
  /// **'This record no longer counts after that. The passenger gets a message. Then record the right amount.'**
  String get cashCorrectHelp;

  /// No description provided for @cashCorrectWhy.
  ///
  /// In en, this message translates to:
  /// **'Why is {receipt} wrong?'**
  String cashCorrectWhy(String receipt);

  /// No description provided for @cashCorrectYes.
  ///
  /// In en, this message translates to:
  /// **'Take back this record'**
  String get cashCorrectYes;

  /// No description provided for @cashCorrected.
  ///
  /// In en, this message translates to:
  /// **'Corrected: {reason}'**
  String cashCorrected(String reason);

  /// No description provided for @errorCashReason.
  ///
  /// In en, this message translates to:
  /// **'Say why the record is wrong.'**
  String get errorCashReason;

  /// No description provided for @errorCashSettled.
  ///
  /// In en, this message translates to:
  /// **'This cash is already in a payout. Please ask for help.'**
  String get errorCashSettled;

  /// No description provided for @cashShort.
  ///
  /// In en, this message translates to:
  /// **'If the commission is more than the card money, the rest is taken from your next payout.'**
  String get cashShort;

  /// No description provided for @boardMissedYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, this passenger did not come'**
  String get boardMissedYes;

  /// No description provided for @askedTitle.
  ///
  /// In en, this message translates to:
  /// **'Question about a complaint'**
  String get askedTitle;

  /// No description provided for @askedTeam.
  ///
  /// In en, this message translates to:
  /// **'Our team'**
  String get askedTeam;

  /// No description provided for @askedYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get askedYou;

  /// No description provided for @askedReply.
  ///
  /// In en, this message translates to:
  /// **'What happened from your side?'**
  String get askedReply;

  /// No description provided for @askedHelp.
  ///
  /// In en, this message translates to:
  /// **'Only our team reads this, not the passenger.'**
  String get askedHelp;

  /// No description provided for @askedClosed.
  ///
  /// In en, this message translates to:
  /// **'This is decided. You have a notification if money goes back.'**
  String get askedClosed;

  /// No description provided for @askedBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get askedBooking;

  /// No description provided for @bookingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get bookingsTitle;

  /// No description provided for @bookingsEvery.
  ///
  /// In en, this message translates to:
  /// **'Every booking and its money'**
  String get bookingsEvery;

  /// No description provided for @bookingsNone.
  ///
  /// In en, this message translates to:
  /// **'You have no bookings yet.'**
  String get bookingsNone;

  /// No description provided for @bookingsHelp.
  ///
  /// In en, this message translates to:
  /// **'The passenger pays us. We keep the commission and send the rest to your bank after the trip. With cash, your driver has the fare and we take the commission off your next payout.'**
  String get bookingsHelp;

  /// No description provided for @bookingsWho.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get bookingsWho;

  /// No description provided for @bookingsSeats.
  ///
  /// In en, this message translates to:
  /// **'{name}, seats: {count}'**
  String bookingsSeats(String name, String count);

  /// No description provided for @bookingsVan.
  ///
  /// In en, this message translates to:
  /// **'{name}, full van'**
  String bookingsVan(String name);

  /// No description provided for @bookingsAway.
  ///
  /// In en, this message translates to:
  /// **'Moved to another company'**
  String get bookingsAway;

  /// No description provided for @bookingsCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get bookingsCash;

  /// No description provided for @bookingsMore.
  ///
  /// In en, this message translates to:
  /// **'Show older bookings'**
  String get bookingsMore;

  /// No description provided for @layoutChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose the seat layout'**
  String get layoutChoose;

  /// No description provided for @layoutStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard van'**
  String get layoutStandard;

  /// No description provided for @layoutStandardHelp.
  ///
  /// In en, this message translates to:
  /// **'All passenger seats can be booked'**
  String get layoutStandardHelp;

  /// No description provided for @layoutBus.
  ///
  /// In en, this message translates to:
  /// **'Bus-style van'**
  String get layoutBus;

  /// No description provided for @layoutBusHelp.
  ///
  /// In en, this message translates to:
  /// **'The last row is unavailable'**
  String get layoutBusHelp;

  /// No description provided for @layoutNone.
  ///
  /// In en, this message translates to:
  /// **'No seats, full van only'**
  String get layoutNone;

  /// No description provided for @layoutNoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Only the front seat. Passengers hire the whole van'**
  String get layoutNoneHelp;

  /// No description provided for @layoutCustom.
  ///
  /// In en, this message translates to:
  /// **'Own layout'**
  String get layoutCustom;

  /// No description provided for @layoutCustomHelp.
  ///
  /// In en, this message translates to:
  /// **'Save first, then place the seats and choose which are available'**
  String get layoutCustomHelp;

  /// No description provided for @layoutCounts.
  ///
  /// In en, this message translates to:
  /// **'{open} available, {closed} unavailable'**
  String layoutCounts(String open, String closed);

  /// No description provided for @layoutStartFrom.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get layoutStartFrom;

  /// No description provided for @openSeatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Seats available on this trip'**
  String get openSeatsTitle;

  /// No description provided for @openSeatsHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap a seat to make it unavailable on this trip, or available again. The layout of the van stays the same.'**
  String get openSeatsHelp;

  /// No description provided for @openSeatsBookedStay.
  ///
  /// In en, this message translates to:
  /// **'Booked seats stay as they are.'**
  String get openSeatsBookedStay;

  /// No description provided for @openSeatsAsVan.
  ///
  /// In en, this message translates to:
  /// **'As in the van'**
  String get openSeatsAsVan;

  /// No description provided for @openSeatsOwn.
  ///
  /// In en, this message translates to:
  /// **'Chosen for this trip'**
  String get openSeatsOwn;

  /// No description provided for @openSeatsSave.
  ///
  /// In en, this message translates to:
  /// **'Save the seats'**
  String get openSeatsSave;

  /// No description provided for @openSeatsChoice.
  ///
  /// In en, this message translates to:
  /// **'Seat choice'**
  String get openSeatsChoice;

  /// No description provided for @openSeatsPlan.
  ///
  /// In en, this message translates to:
  /// **'Seat plan'**
  String get openSeatsPlan;

  /// No description provided for @seatsAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available seats'**
  String get seatsAvailable;

  /// No description provided for @seatsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable seats'**
  String get seatsUnavailable;

  /// No description provided for @seatsBooked.
  ///
  /// In en, this message translates to:
  /// **'Booked seats'**
  String get seatsBooked;

  /// No description provided for @seatsHeld.
  ///
  /// In en, this message translates to:
  /// **'Being paid for now'**
  String get seatsHeld;

  /// No description provided for @seatsLeft.
  ///
  /// In en, this message translates to:
  /// **'Remaining seats'**
  String get seatsLeft;

  /// No description provided for @seatsNobody.
  ///
  /// In en, this message translates to:
  /// **'none'**
  String get seatsNobody;

  /// No description provided for @errorSeatInUse.
  ///
  /// In en, this message translates to:
  /// **'Somebody has booked or is booking one of these seats. It stays as it is.'**
  String get errorSeatInUse;

  /// No description provided for @errorSeatsChanged.
  ///
  /// In en, this message translates to:
  /// **'The seats of the van have changed. Choose the seats of this trip again.'**
  String get errorSeatsChanged;

  /// No description provided for @errorSeatsFixed.
  ///
  /// In en, this message translates to:
  /// **'The seats of this trip cannot be changed any more.'**
  String get errorSeatsFixed;

  /// No description provided for @errorNoSeatsOpen.
  ///
  /// In en, this message translates to:
  /// **'At least one seat must stay available.'**
  String get errorNoSeatsOpen;

  /// No description provided for @errorNoSeats.
  ///
  /// In en, this message translates to:
  /// **'This van has no seats to sell one by one. Choose Full Van Hire only.'**
  String get errorNoSeats;

  /// No description provided for @layoutCustomApp.
  ///
  /// In en, this message translates to:
  /// **'Choose this, save, and place the seats on the company website'**
  String get layoutCustomApp;

  /// No description provided for @ownReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get ownReviews;

  /// No description provided for @ownReviewsAll.
  ///
  /// In en, this message translates to:
  /// **'All reviews'**
  String get ownReviewsAll;

  /// No description provided for @ownReviewsStars.
  ///
  /// In en, this message translates to:
  /// **'{stars} stars'**
  String ownReviewsStars(String stars);

  /// No description provided for @ownReviewsLow.
  ///
  /// In en, this message translates to:
  /// **'3 stars or less'**
  String get ownReviewsLow;

  /// No description provided for @ownReviewsNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get ownReviewsNewest;

  /// No description provided for @ownReviewsNone.
  ///
  /// In en, this message translates to:
  /// **'No reviews here yet.'**
  String get ownReviewsNone;

  /// No description provided for @ownReviewsNoComment.
  ///
  /// In en, this message translates to:
  /// **'No comment'**
  String get ownReviewsNoComment;

  /// No description provided for @ownReviewsRating.
  ///
  /// In en, this message translates to:
  /// **'Your rating'**
  String get ownReviewsRating;

  /// No description provided for @ownReviewsVans.
  ///
  /// In en, this message translates to:
  /// **'For each van'**
  String get ownReviewsVans;

  /// No description provided for @ownReviewsHow.
  ///
  /// In en, this message translates to:
  /// **'How reviews work'**
  String get ownReviewsHow;

  /// No description provided for @ownReviewsHowText.
  ///
  /// In en, this message translates to:
  /// **'A passenger can write one review for each booking, after the trip. Customers see your rating when they choose a van. You cannot change or delete a review.'**
  String get ownReviewsHowText;

  /// No description provided for @ownSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ownSettings;

  /// No description provided for @ownSettingsProfile.
  ///
  /// In en, this message translates to:
  /// **'Company profile'**
  String get ownSettingsProfile;

  /// No description provided for @ownSettingsName.
  ///
  /// In en, this message translates to:
  /// **'Name customers see'**
  String get ownSettingsName;

  /// No description provided for @ownSettingsNameHelp.
  ///
  /// In en, this message translates to:
  /// **'Customers see the name on every trip and ticket. We checked it with your papers, so only our team can change it.'**
  String get ownSettingsNameHelp;

  /// No description provided for @ownSettingsPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact number'**
  String get ownSettingsPhone;

  /// No description provided for @ownSettingsPhoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Our team calls this number. Customers do not see it.'**
  String get ownSettingsPhoneHelp;

  /// No description provided for @ownSettingsTell.
  ///
  /// In en, this message translates to:
  /// **'Tell me about'**
  String get ownSettingsTell;

  /// No description provided for @ownSettingsBookings.
  ///
  /// In en, this message translates to:
  /// **'A new booking or a cancelled one'**
  String get ownSettingsBookings;

  /// No description provided for @ownSettingsFew.
  ///
  /// In en, this message translates to:
  /// **'A trip with few bookings, the day before'**
  String get ownSettingsFew;

  /// No description provided for @ownSettingsHire.
  ///
  /// In en, this message translates to:
  /// **'A new full van hire request'**
  String get ownSettingsHire;

  /// No description provided for @ownSettingsPapers.
  ///
  /// In en, this message translates to:
  /// **'A paper or licence ends soon'**
  String get ownSettingsPapers;

  /// No description provided for @ownSettingsReviews.
  ///
  /// In en, this message translates to:
  /// **'A new review'**
  String get ownSettingsReviews;

  /// No description provided for @ownSettingsAlways.
  ///
  /// In en, this message translates to:
  /// **'Login codes and messages about payouts, emergencies, moved passengers and your bank account are always on.'**
  String get ownSettingsAlways;

  /// No description provided for @ownSettingsPlatform.
  ///
  /// In en, this message translates to:
  /// **'Set by the platform'**
  String get ownSettingsPlatform;

  /// No description provided for @ownSettingsCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission'**
  String get ownSettingsCommission;

  /// No description provided for @ownSettingsRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund when a passenger cancels'**
  String get ownSettingsRefund;

  /// No description provided for @ownSettingsFrom.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours or more before departure: {percent}%'**
  String ownSettingsFrom(String hours, String percent);

  /// No description provided for @ownSettingsLater.
  ///
  /// In en, this message translates to:
  /// **'Later: {percent}%'**
  String ownSettingsLater(String percent);

  /// No description provided for @ownSettingsRulesHelp.
  ///
  /// In en, this message translates to:
  /// **'For new bookings. Bookings you already have keep the rules they were made under.'**
  String get ownSettingsRulesHelp;

  /// No description provided for @ownSettingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Your name, language and sign out'**
  String get ownSettingsAccount;

  /// No description provided for @ownTodoFew.
  ///
  /// In en, this message translates to:
  /// **'{trip}: only {sold} of {count} seats are sold'**
  String ownTodoFew(String trip, String sold, String count);

  /// No description provided for @ownTodoHire.
  ///
  /// In en, this message translates to:
  /// **'Passengers wait for your price: {count}'**
  String ownTodoHire(String count);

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

  /// No description provided for @rideMine.
  ///
  /// In en, this message translates to:
  /// **'Trips with my car'**
  String get rideMine;

  /// No description provided for @rideNew.
  ///
  /// In en, this message translates to:
  /// **'Create a trip'**
  String get rideNew;

  /// No description provided for @rideClosedOwner.
  ///
  /// In en, this message translates to:
  /// **'Car Sharing is not open yet. Prepare your trips now and publish them when it opens.'**
  String get rideClosedOwner;

  /// No description provided for @rideNone.
  ///
  /// In en, this message translates to:
  /// **'You have no trips yet.'**
  String get rideNone;

  /// No description provided for @rideWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly trips'**
  String get rideWeekly;

  /// No description provided for @rideWeeklyOne.
  ///
  /// In en, this message translates to:
  /// **'Weekly trip'**
  String get rideWeeklyOne;

  /// No description provided for @rideOften.
  ///
  /// In en, this message translates to:
  /// **'How often?'**
  String get rideOften;

  /// No description provided for @rideOnce.
  ///
  /// In en, this message translates to:
  /// **'One way'**
  String get rideOnce;

  /// No description provided for @rideOnceHelp.
  ///
  /// In en, this message translates to:
  /// **'Only this journey'**
  String get rideOnceHelp;

  /// No description provided for @rideReturn.
  ///
  /// In en, this message translates to:
  /// **'With a return trip'**
  String get rideReturn;

  /// No description provided for @rideReturnHelp.
  ///
  /// In en, this message translates to:
  /// **'Two trips, booked separately'**
  String get rideReturnHelp;

  /// No description provided for @rideWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get rideWeek;

  /// No description provided for @rideWeekHelp.
  ///
  /// In en, this message translates to:
  /// **'The same days and time each week'**
  String get rideWeekHelp;

  /// No description provided for @rideBackDay.
  ///
  /// In en, this message translates to:
  /// **'Return date'**
  String get rideBackDay;

  /// No description provided for @rideBackLeaves.
  ///
  /// In en, this message translates to:
  /// **'Return leaves at'**
  String get rideBackLeaves;

  /// No description provided for @rideMonFri.
  ///
  /// In en, this message translates to:
  /// **'Mon to Fri'**
  String get rideMonFri;

  /// No description provided for @rideSatSun.
  ///
  /// In en, this message translates to:
  /// **'Sat and Sun'**
  String get rideSatSun;

  /// No description provided for @rideStops.
  ///
  /// In en, this message translates to:
  /// **'Stops on the way'**
  String get rideStops;

  /// No description provided for @rideStop.
  ///
  /// In en, this message translates to:
  /// **'Stop {number}'**
  String rideStop(String number);

  /// No description provided for @rideStopAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a stop'**
  String get rideStopAdd;

  /// No description provided for @rideStopOn.
  ///
  /// In en, this message translates to:
  /// **'People get on here'**
  String get rideStopOn;

  /// No description provided for @rideStopOff.
  ///
  /// In en, this message translates to:
  /// **'People get off here'**
  String get rideStopOff;

  /// No description provided for @rideCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get rideCar;

  /// No description provided for @rideSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats you offer'**
  String get rideSeats;

  /// No description provided for @rideUpTo.
  ///
  /// In en, this message translates to:
  /// **'Up to {count}'**
  String rideUpTo(String count);

  /// No description provided for @rideDetour.
  ///
  /// In en, this message translates to:
  /// **'Longest detour, km'**
  String get rideDetour;

  /// No description provided for @rideBags.
  ///
  /// In en, this message translates to:
  /// **'Bags for each person'**
  String get rideBags;

  /// No description provided for @rideBagKg.
  ///
  /// In en, this message translates to:
  /// **'Weight of a bag, kg'**
  String get rideBagKg;

  /// No description provided for @rideWishes.
  ///
  /// In en, this message translates to:
  /// **'Your wishes'**
  String get rideWishes;

  /// No description provided for @rideOwnerWishes.
  ///
  /// In en, this message translates to:
  /// **'The owner asks for'**
  String get rideOwnerWishes;

  /// No description provided for @rideNoSmoking.
  ///
  /// In en, this message translates to:
  /// **'No smoking'**
  String get rideNoSmoking;

  /// No description provided for @ridePets.
  ///
  /// In en, this message translates to:
  /// **'Pets are welcome'**
  String get ridePets;

  /// No description provided for @rideQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet ride'**
  String get rideQuiet;

  /// No description provided for @rideWomen.
  ///
  /// In en, this message translates to:
  /// **'Women passengers only'**
  String get rideWomen;

  /// No description provided for @ridePrice.
  ///
  /// In en, this message translates to:
  /// **'Your price for each seat'**
  String get ridePrice;

  /// No description provided for @ridePriceHelp.
  ///
  /// In en, this message translates to:
  /// **'Check the price before you publish the trip. It cannot be changed afterwards.'**
  String get ridePriceHelp;

  /// No description provided for @ridePriceFixed.
  ///
  /// In en, this message translates to:
  /// **'After you pay, the price is fixed.'**
  String get ridePriceFixed;

  /// No description provided for @ridePricePlan.
  ///
  /// In en, this message translates to:
  /// **'Days that were already published keep their price.'**
  String get ridePricePlan;

  /// No description provided for @ridePublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get ridePublished;

  /// No description provided for @rideDraftHelp.
  ///
  /// In en, this message translates to:
  /// **'Passengers do not see this trip yet, and the car is not reserved.'**
  String get rideDraftHelp;

  /// No description provided for @rideEdit.
  ///
  /// In en, this message translates to:
  /// **'Change the trip'**
  String get rideEdit;

  /// No description provided for @rideSeatsSave.
  ///
  /// In en, this message translates to:
  /// **'Change the seats'**
  String get rideSeatsSave;

  /// No description provided for @rideSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip this day'**
  String get rideSkip;

  /// No description provided for @rideSkipSure.
  ///
  /// In en, this message translates to:
  /// **'Skip this day? You cannot bring it back.'**
  String get rideSkipSure;

  /// No description provided for @rideSkipped.
  ///
  /// In en, this message translates to:
  /// **'You skip this day'**
  String get rideSkipped;

  /// No description provided for @rideEnd.
  ///
  /// In en, this message translates to:
  /// **'End the weekly trip'**
  String get rideEnd;

  /// No description provided for @rideEndSure.
  ///
  /// In en, this message translates to:
  /// **'End this weekly trip? Its coming days go off sale.'**
  String get rideEndSure;

  /// No description provided for @rideSeatsPrice.
  ///
  /// In en, this message translates to:
  /// **'{count} seats, {price} each'**
  String rideSeatsPrice(String count, String price);

  /// No description provided for @rideNotPublished.
  ///
  /// In en, this message translates to:
  /// **'Not published: {reason}'**
  String rideNotPublished(String reason);

  /// No description provided for @rideSomebody.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get rideSomebody;

  /// No description provided for @errorRidePast.
  ///
  /// In en, this message translates to:
  /// **'The departure is in the past.'**
  String get errorRidePast;

  /// No description provided for @errorRideClosed.
  ///
  /// In en, this message translates to:
  /// **'Car Sharing is not open for this day yet.'**
  String get errorRideClosed;

  /// No description provided for @errorRideOwner.
  ///
  /// In en, this message translates to:
  /// **'You are not approved as a car owner yet.'**
  String get errorRideOwner;

  /// No description provided for @errorRideCar.
  ///
  /// In en, this message translates to:
  /// **'This car is not approved yet, or not in use.'**
  String get errorRideCar;

  /// No description provided for @errorRidePapers.
  ///
  /// In en, this message translates to:
  /// **'The insurance or revenue licence of the car ends before the trip does.'**
  String get errorRidePapers;

  /// No description provided for @errorRideDriver.
  ///
  /// In en, this message translates to:
  /// **'Your driving licence is not approved yet.'**
  String get errorRideDriver;

  /// No description provided for @errorRideLicence.
  ///
  /// In en, this message translates to:
  /// **'Your driving licence ends before the trip does.'**
  String get errorRideLicence;

  /// No description provided for @errorRideAway.
  ///
  /// In en, this message translates to:
  /// **'You have a day off at that time.'**
  String get errorRideAway;

  /// No description provided for @errorRideBusy.
  ///
  /// In en, this message translates to:
  /// **'You or this car have another trip at that time.'**
  String get errorRideBusy;

  /// No description provided for @errorRideSeats.
  ///
  /// In en, this message translates to:
  /// **'This car may not offer so many seats.'**
  String get errorRideSeats;

  /// No description provided for @errorRideDetour.
  ///
  /// In en, this message translates to:
  /// **'The detour is longer than allowed.'**
  String get errorRideDetour;

  /// No description provided for @errorRideLow.
  ///
  /// In en, this message translates to:
  /// **'The price is lower than allowed.'**
  String get errorRideLow;

  /// No description provided for @errorRideHigh.
  ///
  /// In en, this message translates to:
  /// **'The price is higher than allowed.'**
  String get errorRideHigh;

  /// No description provided for @errorRideBack.
  ///
  /// In en, this message translates to:
  /// **'The way back starts after the arrival.'**
  String get errorRideBack;

  /// No description provided for @errorRideStops.
  ///
  /// In en, this message translates to:
  /// **'Check the stops. They go in the order of travel, each place once, and people get on or off there.'**
  String get errorRideStops;

  /// No description provided for @errorRideNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {from} to {to}.'**
  String errorRideNumber(String from, String to);

  /// No description provided for @errorRideCarNone.
  ///
  /// In en, this message translates to:
  /// **'Choose a car.'**
  String get errorRideCarNone;

  /// No description provided for @errorRideUnregistered.
  ///
  /// In en, this message translates to:
  /// **'Send your registration as a car owner first.'**
  String get errorRideUnregistered;

  /// No description provided for @rideTitle.
  ///
  /// In en, this message translates to:
  /// **'Share a car on your route'**
  String get rideTitle;

  /// No description provided for @rideFind.
  ///
  /// In en, this message translates to:
  /// **'Find a car'**
  String get rideFind;

  /// No description provided for @rideCount.
  ///
  /// In en, this message translates to:
  /// **'Cars with room for {people}: {count}'**
  String rideCount(String people, String count);

  /// No description provided for @rideNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No cars with free seats on this day'**
  String get rideNoneFound;

  /// No description provided for @rideNoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Try another day, or look for a van.'**
  String get rideNoneHelp;

  /// No description provided for @rideNoneFiltered.
  ///
  /// In en, this message translates to:
  /// **'No car fits these filters'**
  String get rideNoneFiltered;

  /// No description provided for @rideClosedTitle.
  ///
  /// In en, this message translates to:
  /// **'Car Sharing opens soon'**
  String get rideClosedTitle;

  /// No description provided for @rideClosedHelp.
  ///
  /// In en, this message translates to:
  /// **'You cannot book a car yet.'**
  String get rideClosedHelp;

  /// No description provided for @rideVanInstead.
  ///
  /// In en, this message translates to:
  /// **'Book a van seat instead'**
  String get rideVanInstead;

  /// No description provided for @rideSeatsLeft.
  ///
  /// In en, this message translates to:
  /// **'{free} of {count} seats left'**
  String rideSeatsLeft(String free, String count);

  /// No description provided for @rideOwnerPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo of {name}'**
  String rideOwnerPhoto(String name);

  /// No description provided for @rideInCar.
  ///
  /// In en, this message translates to:
  /// **'In the car'**
  String get rideInCar;

  /// No description provided for @rideSince.
  ///
  /// In en, this message translates to:
  /// **'Shares since {date}'**
  String rideSince(String date);

  /// No description provided for @rideCheckedByUs.
  ///
  /// In en, this message translates to:
  /// **'Checked by us'**
  String get rideCheckedByUs;

  /// No description provided for @rideCheckedList.
  ///
  /// In en, this message translates to:
  /// **'Identity, driving licence, vehicle insurance and revenue licence'**
  String get rideCheckedList;

  /// No description provided for @ridePrivate.
  ///
  /// In en, this message translates to:
  /// **'This is a private car, not a taxi. The owner makes this journey anyway.'**
  String get ridePrivate;

  /// No description provided for @rideBagsEach.
  ///
  /// In en, this message translates to:
  /// **'{count} for each person'**
  String rideBagsEach(String count);

  /// No description provided for @rideBagsKg.
  ///
  /// In en, this message translates to:
  /// **'{count} for each person, {kg} kg each'**
  String rideBagsKg(String count, String kg);

  /// No description provided for @rideLuggage.
  ///
  /// In en, this message translates to:
  /// **'Luggage'**
  String get rideLuggage;

  /// No description provided for @rideBackToAll.
  ///
  /// In en, this message translates to:
  /// **'All cars on {day}'**
  String rideBackToAll(String day);

  /// No description provided for @rideGone.
  ///
  /// In en, this message translates to:
  /// **'This trip cannot be booked any more. Look for another car.'**
  String get rideGone;

  /// No description provided for @rideKept.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get rideKept;

  /// No description provided for @rideSeatFree.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get rideSeatFree;

  /// No description provided for @rideSeatPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get rideSeatPending;

  /// No description provided for @rideSeatColours.
  ///
  /// In en, this message translates to:
  /// **'What the colours mean'**
  String get rideSeatColours;

  /// No description provided for @rideLadies.
  ///
  /// In en, this message translates to:
  /// **'Seats for women'**
  String get rideLadies;

  /// No description provided for @rideLadiesHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap a seat that only women may book. Tap it again to open it to everyone.'**
  String get rideLadiesHelp;

  /// No description provided for @rideBook.
  ///
  /// In en, this message translates to:
  /// **'Book these seats'**
  String get rideBook;

  /// No description provided for @rideHoldNote.
  ///
  /// In en, this message translates to:
  /// **'Your seats are held for a few minutes while you pay.'**
  String get rideHoldNote;

  /// No description provided for @rideAllWomenNeeded.
  ///
  /// In en, this message translates to:
  /// **'This owner takes women only. Look for another car.'**
  String get rideAllWomenNeeded;

  /// No description provided for @rideNames.
  ///
  /// In en, this message translates to:
  /// **'The owner of this car sees only how many women and men travel. Our team shows the owner names, numbers and places before the trip.'**
  String get rideNames;

  /// No description provided for @rideFee.
  ///
  /// In en, this message translates to:
  /// **'Service fee'**
  String get rideFee;

  /// No description provided for @rideBookedCar.
  ///
  /// In en, this message translates to:
  /// **'Car {plate}, owner {owner}'**
  String rideBookedCar(String plate, String owner);

  /// No description provided for @rideCallOwner.
  ///
  /// In en, this message translates to:
  /// **'Call the owner: {phone}'**
  String rideCallOwner(String phone);

  /// No description provided for @rideTicket.
  ///
  /// In en, this message translates to:
  /// **'Your ticket'**
  String get rideTicket;

  /// No description provided for @rideTicketShow.
  ///
  /// In en, this message translates to:
  /// **'Show my ticket'**
  String get rideTicketShow;

  /// No description provided for @rideTicketHelp.
  ///
  /// In en, this message translates to:
  /// **'Show this to the owner. It works once. Check the number plate before you get in.'**
  String get rideTicketHelp;

  /// No description provided for @rideBooked.
  ///
  /// In en, this message translates to:
  /// **'My car rides'**
  String get rideBooked;

  /// No description provided for @rideBookedNone.
  ///
  /// In en, this message translates to:
  /// **'You have not booked a car yet.'**
  String get rideBookedNone;

  /// No description provided for @rideVanTrips.
  ///
  /// In en, this message translates to:
  /// **'Van bookings are in My trips'**
  String get rideVanTrips;

  /// No description provided for @rideSold.
  ///
  /// In en, this message translates to:
  /// **'{booked} of {count} seats booked'**
  String rideSold(String booked, String count);

  /// No description provided for @ridePeople.
  ///
  /// In en, this message translates to:
  /// **'Passengers'**
  String get ridePeople;

  /// No description provided for @ridePeopleNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody has paid for a seat yet.'**
  String get ridePeopleNone;

  /// No description provided for @ridePaying.
  ///
  /// In en, this message translates to:
  /// **'Seats that somebody is paying for now: {count}'**
  String ridePaying(String count);

  /// No description provided for @errorRideOwn.
  ///
  /// In en, this message translates to:
  /// **'You cannot book a seat in your own car.'**
  String get errorRideOwn;

  /// No description provided for @errorRideBarred.
  ///
  /// In en, this message translates to:
  /// **'You cannot book shared cars at the moment. See the message from our team.'**
  String get errorRideBarred;

  /// No description provided for @errorRidePrice.
  ///
  /// In en, this message translates to:
  /// **'The price of this trip is different. Look at the trip again.'**
  String get errorRidePrice;

  /// No description provided for @errorRideSold.
  ///
  /// In en, this message translates to:
  /// **'Passengers have already booked more seats than this.'**
  String get errorRideSold;

  /// No description provided for @errorRideKept.
  ///
  /// In en, this message translates to:
  /// **'Passengers have asked for this trip, so it stays as it is.'**
  String get errorRideKept;

  /// No description provided for @errorRidePaid.
  ///
  /// In en, this message translates to:
  /// **'Somebody has just paid for a seat. Look at the trip again before you cancel it.'**
  String get errorRidePaid;

  /// No description provided for @refundOwner.
  ///
  /// In en, this message translates to:
  /// **'The trip was cancelled'**
  String get refundOwner;

  /// No description provided for @rideRefundShow.
  ///
  /// In en, this message translates to:
  /// **'See the refund'**
  String get rideRefundShow;

  /// No description provided for @rideEarnTitle.
  ///
  /// In en, this message translates to:
  /// **'Earnings with my car'**
  String get rideEarnTitle;

  /// No description provided for @rideEarnComing.
  ///
  /// In en, this message translates to:
  /// **'Trips still to come'**
  String get rideEarnComing;

  /// No description provided for @rideEarnDone.
  ///
  /// In en, this message translates to:
  /// **'Trips that are over'**
  String get rideEarnDone;

  /// No description provided for @rideEarnTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get rideEarnTrips;

  /// No description provided for @rideEarnNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody has paid for a seat yet.'**
  String get rideEarnNone;

  /// No description provided for @rideEarnLine.
  ///
  /// In en, this message translates to:
  /// **'Paid seats: {seats}. {fares}, less {commission} commission'**
  String rideEarnLine(String seats, String fares, String commission);

  /// No description provided for @rideEarnApart.
  ///
  /// In en, this message translates to:
  /// **'Car Sharing money is kept apart from van bookings.'**
  String get rideEarnApart;

  /// No description provided for @rideEarnAll.
  ///
  /// In en, this message translates to:
  /// **'See all payouts'**
  String get rideEarnAll;

  /// No description provided for @rideRun.
  ///
  /// In en, this message translates to:
  /// **'Your trip'**
  String get rideRun;

  /// No description provided for @rideRunHelp.
  ///
  /// In en, this message translates to:
  /// **'Mark who gets on. Then start the trip. You are paid only for a trip that you have finished.'**
  String get rideRunHelp;

  /// No description provided for @rideBoard.
  ///
  /// In en, this message translates to:
  /// **'Has got on'**
  String get rideBoard;

  /// No description provided for @rideBoardWho.
  ///
  /// In en, this message translates to:
  /// **'{name} has got on'**
  String rideBoardWho(String name);

  /// No description provided for @rideTravelled.
  ///
  /// In en, this message translates to:
  /// **'Travelled'**
  String get rideTravelled;

  /// No description provided for @rideAbsentHelp.
  ///
  /// In en, this message translates to:
  /// **'Mark nobody if everybody came. Whoever did not come gets no money back.'**
  String get rideAbsentHelp;

  /// No description provided for @rideStartSure.
  ///
  /// In en, this message translates to:
  /// **'Start the trip now? Nobody can book or cancel after that.'**
  String get rideStartSure;

  /// No description provided for @rideDone.
  ///
  /// In en, this message translates to:
  /// **'Trip finished'**
  String get rideDone;

  /// No description provided for @rideToFinish.
  ///
  /// In en, this message translates to:
  /// **'Please finish this trip'**
  String get rideToFinish;

  /// No description provided for @errorTicketUsed.
  ///
  /// In en, this message translates to:
  /// **'This ticket has already been checked.'**
  String get errorTicketUsed;

  /// No description provided for @errorTicketWrong.
  ///
  /// In en, this message translates to:
  /// **'This is not a ticket for this trip.'**
  String get errorTicketWrong;

  /// No description provided for @errorTicketCancelled.
  ///
  /// In en, this message translates to:
  /// **'This booking was cancelled.'**
  String get errorTicketCancelled;

  /// No description provided for @errorBoarding.
  ///
  /// In en, this message translates to:
  /// **'Tickets can be checked from one hour before departure until the trip is finished.'**
  String get errorBoarding;

  /// No description provided for @rideUndo.
  ///
  /// In en, this message translates to:
  /// **'Not on board after all'**
  String get rideUndo;

  /// No description provided for @rideCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be used. Allow it in the settings of the phone, or mark the passenger by name.'**
  String get rideCamera;

  /// No description provided for @rideTrackShow.
  ///
  /// In en, this message translates to:
  /// **'Follow the car'**
  String get rideTrackShow;

  /// No description provided for @rideTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Your car is on the way'**
  String get rideTrackTitle;

  /// No description provided for @rideTrackWaiting.
  ///
  /// In en, this message translates to:
  /// **'The trip has not started yet. The car appears here when the owner starts it.'**
  String get rideTrackWaiting;

  /// No description provided for @rideTrackNoPlace.
  ///
  /// In en, this message translates to:
  /// **'The trip has started. We are waiting for the location of the car.'**
  String get rideTrackNoPlace;

  /// No description provided for @rideTrackLeft.
  ///
  /// In en, this message translates to:
  /// **'About {km} km left'**
  String rideTrackLeft(String km);

  /// No description provided for @rideTrackOnly.
  ///
  /// In en, this message translates to:
  /// **'You can see the car only while this trip is running. The time is an estimate, and the line is not the exact road.'**
  String get rideTrackOnly;

  /// No description provided for @rideShareHelp.
  ///
  /// In en, this message translates to:
  /// **'Anybody with the link sees the car, its route and your first name until the trip ends. They do not see your phone or payment.'**
  String get rideShareHelp;

  /// No description provided for @rideFollowTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is on the way to {place}'**
  String rideFollowTitle(String name, String place);

  /// No description provided for @rideFollowOnly.
  ///
  /// In en, this message translates to:
  /// **'This page closes when the trip ends or when the link is stopped. The time is an estimate, and the line is not the exact road.'**
  String get rideFollowOnly;

  /// No description provided for @rideNextStop.
  ///
  /// In en, this message translates to:
  /// **'Next stop'**
  String get rideNextStop;

  /// No description provided for @rideKmLeft.
  ///
  /// In en, this message translates to:
  /// **'Distance left'**
  String get rideKmLeft;

  /// No description provided for @rideKm.
  ///
  /// In en, this message translates to:
  /// **'About {km} km'**
  String rideKm(String km);

  /// No description provided for @rideArrives.
  ///
  /// In en, this message translates to:
  /// **'Arrives about'**
  String get rideArrives;

  /// No description provided for @rideOnlyDuring.
  ///
  /// In en, this message translates to:
  /// **'Your place is shared only from start to finish of this trip.'**
  String get rideOnlyDuring;

  /// No description provided for @rideSeen.
  ///
  /// In en, this message translates to:
  /// **'Passengers can see you'**
  String get rideSeen;

  /// No description provided for @rideUnseen.
  ///
  /// In en, this message translates to:
  /// **'Your passengers cannot see the car yet. The Android app sends your place during the trip.'**
  String get rideUnseen;

  /// No description provided for @rideGpsWhy.
  ///
  /// In en, this message translates to:
  /// **'Your passengers see where the car is.'**
  String get rideGpsWhy;

  /// No description provided for @rideGpsOff.
  ///
  /// In en, this message translates to:
  /// **'Your passengers cannot see the car.'**
  String get rideGpsOff;

  /// No description provided for @safeTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get safeTitle;

  /// No description provided for @safeContactHelp.
  ///
  /// In en, this message translates to:
  /// **'This person gets a text message with a link to your trip when you press the emergency button.'**
  String get safeContactHelp;

  /// No description provided for @safeContactNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody yet. Add somebody you trust.'**
  String get safeContactNone;

  /// No description provided for @safeContactSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get safeContactSaved;

  /// No description provided for @safeReport.
  ///
  /// In en, this message translates to:
  /// **'Report or block'**
  String get safeReport;

  /// No description provided for @safeUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Unsafe driving'**
  String get safeUnsafe;

  /// No description provided for @safeRude.
  ///
  /// In en, this message translates to:
  /// **'Rude or threatening'**
  String get safeRude;

  /// No description provided for @safeCar.
  ///
  /// In en, this message translates to:
  /// **'Different car or driver'**
  String get safeCar;

  /// No description provided for @safeMoney.
  ///
  /// In en, this message translates to:
  /// **'Asked for more money'**
  String get safeMoney;

  /// No description provided for @safeBlock.
  ///
  /// In en, this message translates to:
  /// **'Block this person. You will not see each other’s trips.'**
  String get safeBlock;

  /// No description provided for @safeBlockPaid.
  ///
  /// In en, this message translates to:
  /// **'Seats that are paid stay booked.'**
  String get safeBlockPaid;

  /// No description provided for @safeSecret.
  ///
  /// In en, this message translates to:
  /// **'This person does not see who reported them.'**
  String get safeSecret;

  /// No description provided for @safeSend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get safeSend;

  /// No description provided for @safeOnlyBlock.
  ///
  /// In en, this message translates to:
  /// **'Only block'**
  String get safeOnlyBlock;

  /// No description provided for @safeBlocked.
  ///
  /// In en, this message translates to:
  /// **'People you blocked'**
  String get safeBlocked;

  /// No description provided for @safeAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow again'**
  String get safeAllow;

  /// No description provided for @safeTeam.
  ///
  /// In en, this message translates to:
  /// **'Your report goes to our team.'**
  String get safeTeam;

  /// No description provided for @safeShare.
  ///
  /// In en, this message translates to:
  /// **'Share my trip'**
  String get safeShare;

  /// No description provided for @rateTitle.
  ///
  /// In en, this message translates to:
  /// **'How was your ride?'**
  String get rateTitle;

  /// No description provided for @rateStars.
  ///
  /// In en, this message translates to:
  /// **'{stars} of 5 stars'**
  String rateStars(String stars);

  /// No description provided for @rate1.
  ///
  /// In en, this message translates to:
  /// **'Very bad'**
  String get rate1;

  /// No description provided for @rate2.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get rate2;

  /// No description provided for @rate3.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get rate3;

  /// No description provided for @rate4.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get rate4;

  /// No description provided for @rate5.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get rate5;

  /// No description provided for @rateChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose 1 to 5 stars'**
  String get rateChoose;

  /// No description provided for @rateMore.
  ///
  /// In en, this message translates to:
  /// **'Tell others more, if you like'**
  String get rateMore;

  /// No description provided for @rateBoth.
  ///
  /// In en, this message translates to:
  /// **'The other person also rates you. You both see the reviews after both are written, or after 7 days.'**
  String get rateBoth;

  /// No description provided for @rateInstead.
  ///
  /// In en, this message translates to:
  /// **'Report a problem instead'**
  String get rateInstead;

  /// No description provided for @rateSend.
  ///
  /// In en, this message translates to:
  /// **'Send review'**
  String get rateSend;

  /// No description provided for @rateRide.
  ///
  /// In en, this message translates to:
  /// **'Rate this ride'**
  String get rateRide;

  /// No description provided for @rateUntil.
  ///
  /// In en, this message translates to:
  /// **'You can rate until {time}.'**
  String rateUntil(String time);

  /// No description provided for @rateMine.
  ///
  /// In en, this message translates to:
  /// **'Your review'**
  String get rateMine;

  /// No description provided for @rateTheirs.
  ///
  /// In en, this message translates to:
  /// **'What the other person wrote'**
  String get rateTheirs;

  /// No description provided for @rateTheirsNone.
  ///
  /// In en, this message translates to:
  /// **'There is no review from the other person that you can see.'**
  String get rateTheirsNone;

  /// No description provided for @rateOver.
  ///
  /// In en, this message translates to:
  /// **'This trip cannot be rated now. It is possible for 7 days after the trip.'**
  String get rateOver;

  /// No description provided for @rateWritten.
  ///
  /// In en, this message translates to:
  /// **'You have already rated this trip.'**
  String get rateWritten;

  /// No description provided for @rateReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get rateReviews;

  /// No description provided for @rateFrom.
  ///
  /// In en, this message translates to:
  /// **'{average} (reviews: {count})'**
  String rateFrom(String average, String count);

  /// No description provided for @rateRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rateRating;

  /// No description provided for @rateNone.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get rateNone;

  /// No description provided for @rateTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn'**
  String get rateTurn;

  /// No description provided for @rateWho.
  ///
  /// In en, this message translates to:
  /// **'Rate {name}'**
  String rateWho(String name);

  /// No description provided for @rateYours.
  ///
  /// In en, this message translates to:
  /// **'Your rating'**
  String get rateYours;

  /// No description provided for @profileSee.
  ///
  /// In en, this message translates to:
  /// **'See the owner and the reviews'**
  String get profileSee;

  /// No description provided for @profileFinished.
  ///
  /// In en, this message translates to:
  /// **'Trips finished'**
  String get profileFinished;

  /// No description provided for @profileCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by owner'**
  String get profileCancelled;

  /// No description provided for @profileBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the car'**
  String get profileBack;

  /// No description provided for @rideOffSale.
  ///
  /// In en, this message translates to:
  /// **'We took this trip off sale. Passengers who have booked keep their seats.'**
  String get rideOffSale;

  /// No description provided for @rideStopped.
  ///
  /// In en, this message translates to:
  /// **'We cancelled this trip. Passengers get everything back.'**
  String get rideStopped;

  /// No description provided for @rideOffSalePill.
  ///
  /// In en, this message translates to:
  /// **'Off sale'**
  String get rideOffSalePill;

  /// No description provided for @msgOwner.
  ///
  /// In en, this message translates to:
  /// **'Contact the owner'**
  String get msgOwner;

  /// No description provided for @msgPassenger.
  ///
  /// In en, this message translates to:
  /// **'Contact the passenger'**
  String get msgPassenger;

  /// No description provided for @msgCall.
  ///
  /// In en, this message translates to:
  /// **'Call {phone}'**
  String msgCall(String phone);

  /// No description provided for @msgHelp.
  ///
  /// In en, this message translates to:
  /// **'You see each other\'s phone number only after booking, and only until the trip is finished.'**
  String get msgHelp;

  /// No description provided for @msgNone.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get msgNone;

  /// No description provided for @msgText.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get msgText;

  /// No description provided for @errorMsgClosed.
  ///
  /// In en, this message translates to:
  /// **'You cannot write to each other any more.'**
  String get errorMsgClosed;

  /// No description provided for @errorMsgMany.
  ///
  /// In en, this message translates to:
  /// **'You have written very many messages. Please call.'**
  String get errorMsgMany;

  /// No description provided for @askPlace.
  ///
  /// In en, this message translates to:
  /// **'Another place'**
  String get askPlace;

  /// No description provided for @askPlaceLink.
  ///
  /// In en, this message translates to:
  /// **'Ask for another place'**
  String get askPlaceLink;

  /// No description provided for @askPlaceHelp.
  ///
  /// In en, this message translates to:
  /// **'Ask the owner to stop at another place before you book. The way may get at most {km} km longer.'**
  String askPlaceHelp(String km);

  /// No description provided for @askPlaceOn.
  ///
  /// In en, this message translates to:
  /// **'Get on there'**
  String get askPlaceOn;

  /// No description provided for @askPlaceOff.
  ///
  /// In en, this message translates to:
  /// **'Get off there'**
  String get askPlaceOff;

  /// No description provided for @askPlaceSend.
  ///
  /// In en, this message translates to:
  /// **'Ask the owner'**
  String get askPlaceSend;

  /// No description provided for @askPlaceSent.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an answer'**
  String get askPlaceSent;

  /// No description provided for @askPlaceYes.
  ///
  /// In en, this message translates to:
  /// **'The car stops there'**
  String get askPlaceYes;

  /// No description provided for @askPlaceNo.
  ///
  /// In en, this message translates to:
  /// **'The owner said no'**
  String get askPlaceNo;

  /// No description provided for @askPlaceMore.
  ///
  /// In en, this message translates to:
  /// **'About {km} km and {minutes} minutes more'**
  String askPlaceMore(String km, String minutes);

  /// No description provided for @askPlaceUse.
  ///
  /// In en, this message translates to:
  /// **'Book with this place'**
  String get askPlaceUse;

  /// No description provided for @askPlaceOwner.
  ///
  /// In en, this message translates to:
  /// **'Passengers ask for another place'**
  String get askPlaceOwner;

  /// No description provided for @askPlaceWhoOn.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to get on here'**
  String askPlaceWhoOn(String name);

  /// No description provided for @askPlaceWhoOff.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to get off here'**
  String askPlaceWhoOff(String name);

  /// No description provided for @askPlaceAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a place'**
  String get askPlaceAdd;

  /// No description provided for @askPlaceTimes.
  ///
  /// In en, this message translates to:
  /// **'The times of the other stops stay as they are.'**
  String get askPlaceTimes;

  /// No description provided for @errorPlaceFar.
  ///
  /// In en, this message translates to:
  /// **'This place is too far from the way of the car.'**
  String get errorPlaceFar;

  /// No description provided for @errorPlaceThere.
  ///
  /// In en, this message translates to:
  /// **'The car already stops there.'**
  String get errorPlaceThere;

  /// No description provided for @errorPlaceAsked.
  ///
  /// In en, this message translates to:
  /// **'You have already asked for this place.'**
  String get errorPlaceAsked;

  /// No description provided for @errorPlaceMany.
  ///
  /// In en, this message translates to:
  /// **'You can ask for three places on one trip.'**
  String get errorPlaceMany;

  /// No description provided for @errorPlaceAnswered.
  ///
  /// In en, this message translates to:
  /// **'This request has an answer already.'**
  String get errorPlaceAnswered;

  /// No description provided for @dashHello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String dashHello(String name);

  /// No description provided for @dashNext.
  ///
  /// In en, this message translates to:
  /// **'Next trip'**
  String get dashNext;

  /// No description provided for @dashNone.
  ///
  /// In en, this message translates to:
  /// **'No trip is planned yet.'**
  String get dashNone;

  /// No description provided for @dashPayout.
  ///
  /// In en, this message translates to:
  /// **'Next payout'**
  String get dashPayout;

  /// No description provided for @dashPaperEnds.
  ///
  /// In en, this message translates to:
  /// **'{paper} ends on {day}. Send the new one before that day.'**
  String dashPaperEnds(String paper, String day);

  /// No description provided for @dashPaperOver.
  ///
  /// In en, this message translates to:
  /// **'{paper} ended on {day}. Send the new one now.'**
  String dashPaperOver(String paper, String day);

  /// No description provided for @rideDays.
  ///
  /// In en, this message translates to:
  /// **'Days with cars'**
  String get rideDays;

  /// No description provided for @rideDayCars.
  ///
  /// In en, this message translates to:
  /// **'Cars: {count}'**
  String rideDayCars(String count);

  /// No description provided for @rideDayFrom.
  ///
  /// In en, this message translates to:
  /// **'from {price}'**
  String rideDayFrom(String price);

  /// No description provided for @rideVia.
  ///
  /// In en, this message translates to:
  /// **'Stop on the way, if you need one'**
  String get rideVia;

  /// No description provided for @rideViaRemove.
  ///
  /// In en, this message translates to:
  /// **'Without this stop'**
  String get rideViaRemove;

  /// No description provided for @rideBagsNeeded.
  ///
  /// In en, this message translates to:
  /// **'Large bags'**
  String get rideBagsNeeded;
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
