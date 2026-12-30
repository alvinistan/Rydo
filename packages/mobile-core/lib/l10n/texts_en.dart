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
  String get fileOpen => 'Open full size';

  @override
  String get fileFailed => 'The file cannot be shown.';

  @override
  String get ownDashboard => 'Dashboard';

  @override
  String get ownRegistration => 'My registration';

  @override
  String get ownBank => 'Bank account';

  @override
  String get ownVehicles => 'Vehicles';

  @override
  String get ownDrivers => 'Drivers';

  @override
  String ownHello(String name) {
    return 'Welcome, $name';
  }

  @override
  String get ownTodo => 'Needs you today';

  @override
  String get ownTodoNone => 'Nothing is waiting for you.';

  @override
  String get ownTodoStart => 'Register your company or van';

  @override
  String get ownTodoCompany => 'Complete your registration';

  @override
  String get ownTodoBank => 'Add a bank account for your earnings';

  @override
  String get ownTodoFirstVehicle => 'Add your first vehicle';

  @override
  String ownTodoVehicle(String vehicle) {
    return '$vehicle: complete it and send it for checking';
  }

  @override
  String ownTodoPaper(String vehicle, String paper, String date) {
    return '$vehicle: $paper ends on $date';
  }

  @override
  String ownTodoDriver(String vehicle) {
    return '$vehicle has no driver';
  }

  @override
  String get ownOpen => 'Open';

  @override
  String get ownTripsLater =>
      'Trips and bookings appear here when they are ready.';

  @override
  String get ownRegisterTitle => 'Register your company or van';

  @override
  String get ownDetails => 'Your details';

  @override
  String get ownWho => 'Who owns the vehicles?';

  @override
  String get ownPrivate => 'I do, as a person';

  @override
  String get ownBusiness => 'A registered business';

  @override
  String get ownNameHint => 'Full name as on the identity card';

  @override
  String get ownBusinessName => 'Business name';

  @override
  String get ownBusinessNumber => 'Business registration number';

  @override
  String get ownIdentityNumber => 'Identity card number';

  @override
  String get ownAddress => 'Address';

  @override
  String get ownTown => 'Town';

  @override
  String get ownPhone => 'Phone';

  @override
  String get ownPapers => 'Papers we need';

  @override
  String get docIdentityFront => 'Identity card, front';

  @override
  String get docIdentityBack => 'Identity card, back';

  @override
  String get docBusiness => 'Business registration';

  @override
  String get docAddress => 'Proof of address, not older than 3 months';

  @override
  String get docBankProof => 'Bank book or statement';

  @override
  String get ownOneAccount => 'One company account';

  @override
  String get ownOneAccountHelp =>
      'Add as many vans as you have. Each van gets its own driver, login and schedule. All earnings go to one company bank account.';

  @override
  String get ownChecking =>
      'We are checking your registration. You can add vans and drivers meanwhile.';

  @override
  String get ownFromUs => 'Message from us';

  @override
  String get ownBankTitle => 'Where we send your earnings';

  @override
  String get ownBankName => 'Bank';

  @override
  String get ownBankChoose => 'Choose the bank';

  @override
  String get ownBranch => 'Branch';

  @override
  String get ownBranchCode => 'Branch code, 3 digits';

  @override
  String get ownAccountNumber => 'Account number';

  @override
  String get ownHolder => 'Name on the account';

  @override
  String get ownHolderHint =>
      'The account must be in your name or your company name.';

  @override
  String get ownPayouts => 'Payouts';

  @override
  String get ownPayoutsHelp =>
      'No money is sent to an account that is not approved. Payouts start together with trips.';

  @override
  String get ownBankChange => 'If you change it later';

  @override
  String get ownBankChangeHelp =>
      'We send you an SMS and check the new account first. Until then, payouts go to the old one.';

  @override
  String ownBankEnding(String bank, String digits) {
    return '$bank, ending $digits';
  }

  @override
  String get ownVehicleAdd => 'Add a vehicle';

  @override
  String get ownVehicleNone => 'No vehicles yet.';

  @override
  String ownSeatsVerified(String count) {
    return '$count verified seats';
  }

  @override
  String get ownSeatsNotVerified => 'Seats not verified yet';

  @override
  String ownDriverIs(String name) {
    return 'Driver: $name';
  }

  @override
  String get ownNoDriver => 'No driver yet';

  @override
  String get ownBrand => 'Brand';

  @override
  String get ownModel => 'Model';

  @override
  String get ownVariant => 'Model code';

  @override
  String get ownChoose => 'Choose';

  @override
  String get ownYear => 'Year';

  @override
  String get ownPlate => 'Registration number';

  @override
  String get ownSeats => 'Passenger seats on the registration';

  @override
  String get ownSeatsHint =>
      'Do not count the driver. The model does not tell us the seats, so we read them from your registration.';

  @override
  String get ownAc => 'Air conditioned';

  @override
  String get ownLuggage => 'Large bags that fit';

  @override
  String get ownColour => 'Colour';

  @override
  String get ownFeatures => 'Features';

  @override
  String get ownEdit => 'Edit details';

  @override
  String get ownCancel => 'Cancel';

  @override
  String get ownVehicleDetails => 'Details';

  @override
  String get ownWhoDrives => 'Who drives this van?';

  @override
  String ownMainDriver(String date) {
    return 'Main driver since $date';
  }

  @override
  String ownBackupDriver(String date) {
    return 'Backup driver since $date';
  }

  @override
  String ownFromDate(String date) {
    return 'From $date';
  }

  @override
  String get ownEarlierDrivers => 'Earlier drivers';

  @override
  String ownDates(String from, String until) {
    return '$from to $until';
  }

  @override
  String get ownDriver => 'Driver';

  @override
  String get ownFirstDay => 'From';

  @override
  String get ownSetMain => 'Make main driver';

  @override
  String get ownSetBackup => 'Add as backup driver';

  @override
  String get ownEnd => 'End';

  @override
  String get ownAddDriverFirst => 'Add a driver first.';

  @override
  String get ownVehiclePapers => 'Papers';

  @override
  String get docRegistration => 'Registration';

  @override
  String get docInsurance => 'Insurance';

  @override
  String get docRevenue => 'Revenue licence';

  @override
  String get docFitness => 'Fitness certificate';

  @override
  String get docPermit => 'Passenger permit';

  @override
  String get ownPhotos => 'Photos';

  @override
  String get viewFront => 'Front';

  @override
  String get viewBack => 'Back';

  @override
  String get viewLeft => 'Left side';

  @override
  String get viewRight => 'Right side';

  @override
  String get viewInsideFront => 'Inside, front';

  @override
  String get viewInsideSeats => 'Inside, seats';

  @override
  String get ownPassengerSeats => 'Passenger seats';

  @override
  String get ownDeclared => 'You declared';

  @override
  String get ownOnRegistration => 'On the registration';

  @override
  String get ownConfirmed => 'Confirmed by us';

  @override
  String get ownNotYet => 'Not yet';

  @override
  String get ownSeatLimit =>
      'You can never sell more than the confirmed number.';

  @override
  String get ownLayout => 'Seat layout';

  @override
  String get ownLayoutHelp => 'Tap a seat to change it';

  @override
  String get ownLayoutMove => 'Move seats';

  @override
  String get ownLayoutMoveHelp =>
      'Tap a seat to take it out, and an empty place to put one in.';

  @override
  String get ownLayoutDone => 'Finish moving';

  @override
  String get seatNormal => 'Normal';

  @override
  String get seatLadies => 'Ladies';

  @override
  String get seatClosed => 'Closed';

  @override
  String get seatDriver => 'Driver';

  @override
  String seatEmpty(String row, String column) {
    return 'Empty place, row $row, place $column';
  }

  @override
  String seatName(String label, String kind) {
    return 'Seat $label, $kind';
  }

  @override
  String ownLayoutSum(String count, String ladies) {
    return '$count seats on sale, $ladies for ladies';
  }

  @override
  String get ownLayoutSave => 'Save layout';

  @override
  String ownPhotosMissing(String count) {
    return '$count photos are still missing.';
  }

  @override
  String get ownInUse => 'In use';

  @override
  String get ownNotInUse => 'Not available';

  @override
  String get ownPause => 'Take out of use for now';

  @override
  String get ownUseAgain => 'Use again';

  @override
  String get ownRetire => 'I sold this vehicle';

  @override
  String ownRetireSure(String vehicle) {
    return 'Remove $vehicle from your company? Its history is kept.';
  }

  @override
  String get ownRemove => 'Remove';

  @override
  String get ownVehicleChecking =>
      'We are checking this vehicle. You can publish trips after we confirm the seats.';

  @override
  String get ownRenewal => 'New papers are being checked';

  @override
  String get ownDriverList => 'One driver account for each van';

  @override
  String get ownDriverNone => 'No drivers yet.';

  @override
  String ownDriverYou(String name) {
    return '$name (you)';
  }

  @override
  String get ownVan => 'Van';

  @override
  String get ownLicence => 'Licence';

  @override
  String get ownState => 'State';

  @override
  String get ownNone => 'None';

  @override
  String get ownInvited => 'Invited';

  @override
  String get ownCanDrive => 'Can drive';

  @override
  String get ownCannotDrive => 'Cannot drive yet';

  @override
  String get ownAway => 'Away';

  @override
  String get ownLeft => 'Left the company';

  @override
  String get ownDriverAdd => 'Add a driver';

  @override
  String get ownInvite => 'Send an invitation by SMS';

  @override
  String get ownInviteHelp =>
      'The driver signs in on their own phone and sends their licence. Drivers see trips and passengers, not the company’s money.';

  @override
  String get ownIDrive => 'I drive myself';

  @override
  String get ownIDriveHelp =>
      'Add yourself with your own number and send your licence here.';

  @override
  String get ownLeaveAdd => 'Add days off';

  @override
  String get ownLeaveFrom => 'First day';

  @override
  String get ownLeaveTo => 'Last day';

  @override
  String get ownDriverRemove => 'Remove driver';

  @override
  String ownDriverRemoveSure(String name) {
    return 'Remove $name? They can then work for another company.';
  }

  @override
  String get ownManage => 'Manage';

  @override
  String get errorNeeded => 'Please fill this in.';

  @override
  String get errorIdentity => 'Enter 12 digits, or 9 digits and V or X.';

  @override
  String get errorDigits => 'Enter only digits.';

  @override
  String get errorPlate =>
      'Enter the number as on the plate, for example PA-1234.';

  @override
  String get errorPlateUsed =>
      'This vehicle is registered already. If it is yours, contact support.';

  @override
  String get errorYear => 'Enter a year between 1950 and next year.';

  @override
  String get errorSeats => 'Enter a number from 1 to 60.';

  @override
  String get errorDriverTaken =>
      'This number is already a driver, here or at another company.';

  @override
  String get errorDriverBusy =>
      'This driver is the main driver of another vehicle at that time.';

  @override
  String get errorDriverUnavailable => 'This driver is suspended or has left.';

  @override
  String get errorDates => 'Check the two dates.';

  @override
  String get errorLeave => 'The driver is away on some of these days already.';

  @override
  String get errorPicture => 'This picture cannot be read. Try another one.';

  @override
  String get errorBankWaiting =>
      'We are still checking your last bank account.';

  @override
  String get errorCompanySuspended =>
      'This company is suspended. Please contact support.';

  @override
  String get errorManySeats =>
      'There are more seats than this vehicle may have.';

  @override
  String get ownAddVans =>
      'You are registered to share a car. To offer vans too, edit your details, add your address and send its proof. We then check your registration again.';

  @override
  String get shareCar => 'Share your car';

  @override
  String get shareTitle => 'Going that way anyway? Share your car.';

  @override
  String get shareNeeds => 'What you need';

  @override
  String get shareYou => 'You';

  @override
  String get shareNeedsYou => 'Identity card, licence';

  @override
  String get shareYourCar => 'Your car';

  @override
  String get shareNeedsCar =>
      'Registration, vehicle insurance, revenue licence';

  @override
  String get shareForPayouts => 'For payouts';

  @override
  String get shareNeedsBank => 'Your own bank account';

  @override
  String get shareWeCheck =>
      'We check every person and car. You can publish trips after we approve both.';

  @override
  String get shareSameLogin => 'Use the same login as for van bookings.';

  @override
  String get shareRegister => 'Register as a car owner';

  @override
  String shareStep(String step) {
    return 'Step $step of 4';
  }

  @override
  String get shareAbout => 'About you';

  @override
  String get shareLicence => 'Licence and bank';

  @override
  String get shareFeatures => 'Car features';

  @override
  String get shareEmergency => 'Emergency contact';

  @override
  String get shareEmergencyHint =>
      'We call this number only in an emergency. Passengers never see it.';

  @override
  String get shareIdentity => 'Identity card';

  @override
  String get shareNextLicence => 'Next: licence and bank';

  @override
  String get shareNextCar => 'Next: your car';

  @override
  String get shareNextFeatures => 'Next: features';

  @override
  String get shareDrivingLicence => 'Driving licence and photo';

  @override
  String get sharePhotoHint => 'Passengers see your photo.';

  @override
  String get shareSeats => 'Seats, with the driver';

  @override
  String get shareSeatsHint => 'As on the registration certificate.';

  @override
  String get shareMoreCars =>
      'You can add more cars later. Each car is checked on its own.';

  @override
  String get shareGears => 'Gears';

  @override
  String get shareAutomatic => 'Automatic';

  @override
  String get shareManual => 'Manual';

  @override
  String get shareStatus => 'Your registration';

  @override
  String get shareCarOwner => 'Car owner';

  @override
  String get shareApproved => 'You are approved as a car owner.';

  @override
  String get shareChecking =>
      'We are checking your registration. We show the result here.';

  @override
  String shareStillNeeded(String parts) {
    return 'Still needed: $parts';
  }

  @override
  String get shareMyCars => 'My cars';

  @override
  String get shareAddCar => 'Add a car';

  @override
  String get shareCarPapers => 'Papers and photos of the car';

  @override
  String shareSeatsOffered(String count) {
    return '$count seats may be offered on a trip';
  }

  @override
  String get shareInsuranceEnds => 'Insurance ends';

  @override
  String get shareRevenueEnds => 'Revenue licence ends';

  @override
  String get shareTripsLater => 'Publishing trips is not ready yet.';

  @override
  String get shareNoModel => 'My model is not here';

  @override
  String get shareModelName => 'Brand, model and year';

  @override
  String get shareModelAsk => 'Ask us to add it';

  @override
  String get shareModelOpen => 'We are checking this. The answer appears here.';

  @override
  String get shareModelAdded => 'Added. You can choose it in the list now.';

  @override
  String get shareModelRefused => 'We cannot accept this model.';
}
