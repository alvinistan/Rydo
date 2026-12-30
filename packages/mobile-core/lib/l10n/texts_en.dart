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

  @override
  String get goHeading => 'Where are you travelling?';

  @override
  String get goSeats => 'Seat Reservation';

  @override
  String get goVan => 'Full Van Hire';

  @override
  String get goCar => 'Car Sharing';

  @override
  String goSoon(String service) {
    return '$service opens soon.';
  }

  @override
  String get goSoonHelp => 'You can reserve seats now.';

  @override
  String get goFrom => 'From';

  @override
  String get goTo => 'To';

  @override
  String get goDate => 'Date';

  @override
  String get goPassengers => 'Passengers';

  @override
  String get goFind => 'Find seats';

  @override
  String get goDaily => 'See daily vans';

  @override
  String get goPlaces => 'Choose two different places.';

  @override
  String get goTitle => 'Going home? Share the van.';

  @override
  String get goIntro => 'Vans often drive back empty. Take a seat on one.';

  @override
  String get goChecked => 'Checked vans and drivers';

  @override
  String get goCheckedHelp => 'We check the papers and the seat number first.';

  @override
  String get goPriceStays => 'The price does not change';

  @override
  String get goPriceStaysHelp => 'You pay the price that you booked.';

  @override
  String findCount(String people, String count) {
    return 'Vans with room for $people: $count';
  }

  @override
  String findTitle(String from, String to) {
    return '$from to $to';
  }

  @override
  String get findNone => 'No vans with free seats on this day';

  @override
  String get findNoneHelp =>
      'Owners often publish the evening before. Try another day too.';

  @override
  String get findNoneFiltered => 'No van fits these filters';

  @override
  String get findClear => 'Remove the filters';

  @override
  String get findFilters => 'Filters';

  @override
  String findShow(String count) {
    return 'Show vans: $count';
  }

  @override
  String get findAir => 'Air conditioning';

  @override
  String get findAc => 'AC';

  @override
  String get findNoAc => 'Non-AC';

  @override
  String get findSize => 'Vehicle size (passenger seats)';

  @override
  String get findBrand => 'Brand';

  @override
  String get findComfort => 'Comfort';

  @override
  String get findHighRoof => 'High roof';

  @override
  String get findKind => 'Kind of trip';

  @override
  String get findReturn => 'Return trip';

  @override
  String get findDaily => 'Daily van';

  @override
  String get findPrice => 'Price for a seat';

  @override
  String get findPriceFrom => 'From, LKR';

  @override
  String get findPriceTo => 'To, LKR';

  @override
  String findSeatsLeft(String count) {
    return 'Seats left: $count';
  }

  @override
  String get findPerSeat => 'a seat';

  @override
  String get findVerified => 'Verified';

  @override
  String findBags(String count) {
    return 'Large bags: $count';
  }

  @override
  String findBack(String day) {
    return 'All vans on $day';
  }

  @override
  String seatChoose(String count) {
    return 'Choose seats: $count';
  }

  @override
  String get seatChooseButton => 'Choose seats';

  @override
  String get seatFront => 'Front of the van';

  @override
  String get seatFree => 'Free';

  @override
  String get seatYours => 'Yours';

  @override
  String get seatBooked => 'Booked';

  @override
  String get seatHeld => 'On hold';

  @override
  String get seatNotSold => 'Not for sale';

  @override
  String get seatWomen => 'Ladies';

  @override
  String seatOne(String label) {
    return 'Seat $label';
  }

  @override
  String seatMany(String labels) {
    return 'Seats $labels';
  }

  @override
  String get seatNoneChosen => 'No seat chosen';

  @override
  String get seatHoldNote =>
      'Someone is paying for a seat on hold. It may become free again.';

  @override
  String get seatWomenNote =>
      'Seats marked Ladies can be booked for women only.';

  @override
  String get seatFirstNote =>
      'Nobody has booked yet. If someone hires the full van first, these seats are no longer for sale.';

  @override
  String get tripDetailsTitle => 'Trip details';

  @override
  String get tripInVan => 'In this van';

  @override
  String tripSeatCount(String count) {
    return 'Passenger seats: $count';
  }

  @override
  String get tripCancelling => 'Cancelling';

  @override
  String tripCancelTerms(String hours, String percent) {
    return 'Full refund until $hours hours before departure. After that, $percent% of the fare. No refund once the van leaves.';
  }

  @override
  String get payEachSeat => 'Each seat';

  @override
  String get payYourSeats => 'Your seats';

  @override
  String get payTotal => 'Total';

  @override
  String get goOn => 'Continue';

  @override
  String get stopsTitle => 'Pickup and drop-off';

  @override
  String get stopsPickup => 'Where do we pick you up?';

  @override
  String get stopsDropoff => 'Where do you get off?';

  @override
  String get whoTitle => 'Who is travelling?';

  @override
  String get whoYou => 'You';

  @override
  String get whoWoman => 'This seat is for a woman';

  @override
  String get whoWomanNeeded =>
      'This seat can be booked for a woman only. Tick the box or choose another seat.';

  @override
  String get whoPrivacy =>
      'Only the company and the driver of this trip see names and numbers.';

  @override
  String get whoPay => 'Continue to payment';

  @override
  String get payTitle => 'Review and pay';

  @override
  String payHeld(String time) {
    return 'Your seats are held for $time';
  }

  @override
  String payLine(String count, String price) {
    return 'Seats: $count × $price';
  }

  @override
  String get payNoChange =>
      'This price will not change. Any extra needs your approval first.';

  @override
  String get noticeTitle => 'Your van may change';

  @override
  String get noticeText =>
      'Your booking may be transferred to another suitable van operating on the same route and date if the original van does not receive sufficient bookings. You will be notified in advance and provided with updated vehicle and travel details.';

  @override
  String get noticeRight =>
      'If that happens, you can say no and choose a refund or another trip.';

  @override
  String get noticeTick => 'I understand that my van may change';

  @override
  String payButton(String amount) {
    return 'Pay $amount';
  }

  @override
  String get payTick => 'Tick the box above to pay';

  @override
  String get payGiveUp => 'Give up these seats';

  @override
  String get payNotYet =>
      'Online payment is not available yet. Your seats go back on sale when the time is over.';

  @override
  String get payTestTitle => 'Test payment';

  @override
  String get payTestHelp =>
      'No payment company is connected yet. No money is taken. Choose how the test ends.';

  @override
  String get payTestGood => 'Payment works';

  @override
  String get payTestBad => 'Payment fails';

  @override
  String get payFailed =>
      'The payment did not work. Nothing was taken. You can try again.';

  @override
  String get payTooLate =>
      'Your payment came after the seats were gone. We will send the money back.';

  @override
  String get payOver => 'Your time is over';

  @override
  String get payOverHelp =>
      'The seats went back on sale. Nothing was taken from you. Choose again to continue.';

  @override
  String get payChooseAgain => 'Choose seats again';

  @override
  String get bookedTitle => 'Your seats are booked';

  @override
  String bookedReference(String reference) {
    return 'Booking $reference';
  }

  @override
  String bookedVan(String plate, String driver) {
    return 'Van $plate, driver $driver';
  }

  @override
  String get ticketYours => 'Your tickets';

  @override
  String get ticketShow => 'Show my tickets';

  @override
  String get ticketReady => 'Ready to board';

  @override
  String get ticketUsed => 'Used';

  @override
  String get ticketPassenger => 'Passenger';

  @override
  String get ticketSeat => 'Seat';

  @override
  String get ticketHelp => 'Show this to the driver. It works once.';

  @override
  String get mineTitle => 'My trips';

  @override
  String get mineComing => 'Coming up';

  @override
  String get minePast => 'Past';

  @override
  String get mineNone => 'You have no trips yet.';

  @override
  String get minePay => 'Pay now';

  @override
  String get mineUnpaid => 'Not paid yet';

  @override
  String get mineConfirmed => 'Confirmed';

  @override
  String get mineCompleted => 'Completed';

  @override
  String get mineCancelled => 'Cancelled';

  @override
  String get mineExpired => 'Not paid in time';

  @override
  String get mineMissed => 'Did not travel';

  @override
  String get errorSeatTaken =>
      'One of these seats is not free any more. Choose another seat.';

  @override
  String get errorTripGone =>
      'This trip cannot be booked any more. Look for another van.';

  @override
  String get errorManyUnpaid =>
      'You have other bookings that are not paid. Pay or give them up first.';

  @override
  String get errorPassengers => 'Enter a number from 1 to 20.';
}
