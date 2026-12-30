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
  /// **'Not for sale'**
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

  /// No description provided for @tripCancelTerms.
  ///
  /// In en, this message translates to:
  /// **'Full refund until {hours} hours before departure. After that, {percent}% of the fare. No refund once the van leaves.'**
  String tripCancelTerms(String hours, String percent);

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

  /// No description provided for @whoWoman.
  ///
  /// In en, this message translates to:
  /// **'This seat is for a woman'**
  String get whoWoman;

  /// No description provided for @whoWomanNeeded.
  ///
  /// In en, this message translates to:
  /// **'This seat can be booked for a woman only. Tick the box or choose another seat.'**
  String get whoWomanNeeded;

  /// No description provided for @whoPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Only the company and the driver of this trip see names and numbers.'**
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
