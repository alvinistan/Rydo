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
  String get seatNotSold => 'Unavailable';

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
  String refundStepDays(String days, String percent) {
    return '$days days or more before departure: $percent% back';
  }

  @override
  String refundStepHours(String hours, String percent) {
    return '$hours hours or more before departure: $percent% back';
  }

  @override
  String refundStepLast(String percent) {
    return 'Later, until departure: $percent% back';
  }

  @override
  String refundStepAll(String percent) {
    return 'Until departure: $percent% back';
  }

  @override
  String get refundStepNone => 'Nothing comes back after the departure.';

  @override
  String cancelNow(String percent, String time) {
    return 'You get $percent% back if you cancel until $time.';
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
  String get whoWomanNeeded =>
      'This seat can be booked for a woman only. Choose another seat.';

  @override
  String get whoPrivacy =>
      'The company and the driver see only how many women and men travel. Our team shows them names, numbers and places before the trip.';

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

  @override
  String get findAfternoon => 'Afternoon';

  @override
  String get findEvening => 'Evening';

  @override
  String get hireFind => 'Find full vans';

  @override
  String hireTitle(String from, String to) {
    return 'Full vans, $from to $to';
  }

  @override
  String hireCount(String count) {
    return 'Full vans at a fixed price: $count';
  }

  @override
  String get hireNone => 'No full van has a fixed price on this day';

  @override
  String get hireThePrice => 'the full van';

  @override
  String get hireOther => 'Need something different?';

  @override
  String get hireOtherHelp =>
      'Tell owners your time, stops and bags. They send you a price.';

  @override
  String get hireAsk => 'Ask owners for a price';

  @override
  String get hireOnlyYou => 'Only your group travels';

  @override
  String get hireFirstNote =>
      'This van can also be booked by the seat. The first confirmed booking decides, so pay to make it yours.';

  @override
  String get hireButton => 'Hire the full van';

  @override
  String get hireContact => 'Who can the driver call?';

  @override
  String get hireVan => 'Full van';

  @override
  String hirePeople(String count) {
    return '$count passengers';
  }

  @override
  String hireHeld(String time) {
    return 'This van is held for $time';
  }

  @override
  String get hirePayNotYet =>
      'Online payment is not available yet. The van becomes free again when the time is over.';

  @override
  String get hireGiveUp => 'Give up this van';

  @override
  String get hireOverHelp =>
      'The van is no longer held. Nothing was taken from you.';

  @override
  String get hireBooked => 'Your van is booked';

  @override
  String get hireAskTitle => 'Ask for a private van';

  @override
  String get hireTime => 'Pickup time';

  @override
  String get hireBags => 'Large bags';

  @override
  String get hireSize => 'Vehicle size';

  @override
  String get hireAnySize => 'Any size that fits';

  @override
  String get hireAc => 'Air conditioned';

  @override
  String get hireNote => 'Anything owners should know?';

  @override
  String get hireSend => 'Send to owners';

  @override
  String get hireFree => 'Free. You pay only if you accept a price.';

  @override
  String hirePrices(String count) {
    return 'Prices for you: $count';
  }

  @override
  String hireWaiting(String time) {
    return 'No price yet. Owners can answer until $time.';
  }

  @override
  String hireValid(String time) {
    return 'You can accept a price until $time.';
  }

  @override
  String get hireAccept => 'Accept';

  @override
  String get hireIncluded => 'Included';

  @override
  String get hireExtra => 'You pay extra';

  @override
  String get hireFuel => 'Fuel';

  @override
  String get hireTolls => 'Tolls';

  @override
  String get hireParking => 'Parking';

  @override
  String hireWaitingHours(String count) {
    return 'Waiting, hours: $count';
  }

  @override
  String hireExtraHour(String amount) {
    return '$amount for each extra waiting hour';
  }

  @override
  String get hireStop => 'Stop asking';

  @override
  String get hireMine => 'Your price requests';

  @override
  String get hireOpen => 'Waiting for prices';

  @override
  String get hireEnded => 'Ended';

  @override
  String get hireSee => 'See the prices';

  @override
  String get hireBeingPaid => 'You are paying this price';

  @override
  String get errorVanGone => 'This van is no longer free. Choose another one.';

  @override
  String get errorVanSmall => 'This van does not have enough seats.';

  @override
  String get errorHireTime => 'Choose a time at least 3 hours from now.';

  @override
  String get errorHirePaying =>
      'You have already accepted a price. Pay or give up that booking first.';

  @override
  String get errorHireMany =>
      'You have too many open requests. Stop one of them first.';

  @override
  String get errorHireEnded => 'This request has already ended.';

  @override
  String get errorBags => 'Enter a number from 0 to 100.';

  @override
  String get extraTitle => 'Extra charge';

  @override
  String get extraMany => 'Extra charges';

  @override
  String extraAsks(String company) {
    return '$company asks for';
  }

  @override
  String get extraRule =>
      'Nothing is added unless you approve. The trip goes ahead either way.';

  @override
  String extraApprove(String amount) {
    return 'Approve $amount';
  }

  @override
  String get extraReject => 'Do not approve';

  @override
  String get extraAgreed => 'Agreed price';

  @override
  String get extraThis => 'This extra';

  @override
  String get extraEarlier => 'Extras approved before';

  @override
  String get extraTotal => 'New total';

  @override
  String get extraLook => 'See and answer';

  @override
  String get extraWaiting => 'Waiting for your answer';

  @override
  String get extraApproved => 'Approved, not paid yet';

  @override
  String get extraRejected => 'Not approved';

  @override
  String get extraPaid => 'Paid';

  @override
  String get extraGone =>
      'This charge was already answered, paid or taken back.';

  @override
  String get extraPayNotYet =>
      'Online payment is not available yet. Your approval is saved.';

  @override
  String get extraRefund =>
      'This charge was taken back while you paid. The money goes back to you.';

  @override
  String get extraWaitTime => 'Waiting time';

  @override
  String get extraStop => 'Extra stop';

  @override
  String get extraRoute => 'Change of route';

  @override
  String get extraNight => 'Night charge';

  @override
  String get extraToll => 'Toll';

  @override
  String get extraParking => 'Parking';

  @override
  String get extraOther => 'Something else';

  @override
  String get extraTakenBack => 'Taken back';

  @override
  String get movedTitle => 'Your van has changed';

  @override
  String movedTo(String company) {
    return 'You have been moved to $company';
  }

  @override
  String movedWhy(String company) {
    return 'Few people booked the $company van. You now have a seat in another van on the same route and date.';
  }

  @override
  String get movedCanSay => 'You can say no.';

  @override
  String get movedChanges => 'What changes';

  @override
  String get movedCompany => 'Company';

  @override
  String get movedLeaves => 'Leaves';

  @override
  String get movedSeats => 'Seats';

  @override
  String get movedPaid => 'You paid';

  @override
  String get movedMore => 'More to pay';

  @override
  String movedProtected(String company) {
    return 'Your confirmed price is protected, whatever $company charges.';
  }

  @override
  String movedAnswerBy(String time) {
    return 'Please answer by $time.';
  }

  @override
  String movedSilent(String company) {
    return 'If you do not answer, you travel with $company.';
  }

  @override
  String get movedSilentRefund =>
      'If you do not answer, you get your money back.';

  @override
  String get movedOk => 'OK, show my new ticket';

  @override
  String get movedOther => 'Choose another trip';

  @override
  String get movedNo => 'No, refund me';

  @override
  String get movedOtherHelp =>
      'These vans run on the same route and date. You pay nothing more, whatever the seat price is.';

  @override
  String get movedNone => 'No other van has enough free seats for you.';

  @override
  String get movedTake => 'Take this trip';

  @override
  String get movedNoTrip => 'No trip suits me, refund me';

  @override
  String movedFree(String count) {
    return 'Free seats: $count';
  }

  @override
  String get movedSure => 'Cancel this trip and get your money back?';

  @override
  String get movedFee => 'Cancellation fee';

  @override
  String get movedBack => 'You get back';

  @override
  String get movedNoFee =>
      'There is no fee, because the change did not come from you.';

  @override
  String get movedSeatGone => 'Your seat is given to someone else.';

  @override
  String movedRefund(String amount) {
    return 'Refund $amount';
  }

  @override
  String get movedGoBack => 'Go back';

  @override
  String get movedRefused => 'You refused the move';

  @override
  String get movedRefusedHelp =>
      'The trip is cancelled. We tell you when your money is sent.';

  @override
  String get movedLook => 'See the change and answer';

  @override
  String get movedNewTrip => 'Your new trip is booked';

  @override
  String get errorMoveGone =>
      'This trip can no longer be chosen. Choose again.';

  @override
  String get errorMoveAnswered =>
      'The time to answer is over, or you have already answered.';

  @override
  String get cancelTitle => 'Cancel this booking?';

  @override
  String get cancelLink => 'Cancel this booking';

  @override
  String get cancelBackTo => 'The money goes back the way you paid.';

  @override
  String get cancelGone =>
      'Your ticket stops working and others can book your place.';

  @override
  String cancelDo(String amount) {
    return 'Cancel and refund $amount';
  }

  @override
  String get cancelDoNone => 'Cancel without a refund';

  @override
  String get cancelKeep => 'Keep my booking';

  @override
  String get refundTitle => 'Refund';

  @override
  String get refundOnWay => 'On its way to you';

  @override
  String get refundBack => 'Paid back to you';

  @override
  String get refundCheck => 'We are checking this refund';

  @override
  String get refundRefused => 'This refund was not approved';

  @override
  String get refundCancelled => 'You cancelled the booking';

  @override
  String get refundCompany => 'The company cancelled the trip';

  @override
  String get refundTwice => 'You paid twice';

  @override
  String get refundLate => 'Your payment came too late';

  @override
  String get refundAmount => 'The amount was not right';

  @override
  String get refundApproved => 'Refund approved';

  @override
  String get refundSent => 'Sent to your bank';

  @override
  String get refundReceived => 'Money received';

  @override
  String get refundNotYet => 'Not yet';

  @override
  String get refundDepends => 'Depends on your bank';

  @override
  String get refundExtra => 'For an extra charge';

  @override
  String get refundTest =>
      'Test only. No real money moves, because no payment company is connected yet.';

  @override
  String get refundNone => 'No refund is due for this booking.';

  @override
  String get mineDetails => 'Details';

  @override
  String get errorCancelChanged =>
      'The refund has changed. Check the new amount.';

  @override
  String get errorCancelMove => 'Your van has changed. Answer that first.';

  @override
  String get errorCancelLate => 'This booking can no longer be cancelled.';

  @override
  String get goTrips => 'Your trips';

  @override
  String get goTripsNone => 'You have no trips now.';

  @override
  String get goTripsPast => 'Finished trips';

  @override
  String goSold(String sold, String count) {
    return '$sold of $count seats sold';
  }

  @override
  String get goNew => 'New trip for you';

  @override
  String get goAccept => 'Accept';

  @override
  String get goAccepted => 'Accepted';

  @override
  String get goCannot => 'If you cannot drive this trip, call your company.';

  @override
  String get goStart => 'Start this trip';

  @override
  String goStartFrom(String time) {
    return 'You can start it from $time.';
  }

  @override
  String get goFinish => 'Finish this trip';

  @override
  String get goFinishSure => 'Have all passengers got off?';

  @override
  String get goFinishYes => 'Yes, finish the trip';

  @override
  String get goNotYet => 'Not yet';

  @override
  String get goOnRoad => 'On the road';

  @override
  String get goDone => 'Trip complete';

  @override
  String get goDoneHelp => 'Check the van for bags before you leave.';

  @override
  String goPassengersCount(String count) {
    return 'Passengers: $count';
  }

  @override
  String goGetOn(String count) {
    return '$count get on';
  }

  @override
  String goGetOff(String count) {
    return '$count get off';
  }

  @override
  String get goNobody => 'Nobody has booked yet.';

  @override
  String get errorGoEarly =>
      'A trip can be started from one hour before it leaves.';

  @override
  String get errorGoFinishEarly =>
      'A trip cannot be finished before the time it leaves.';

  @override
  String get errorGoNobody =>
      'Nobody has booked this trip, so it cannot be started.';

  @override
  String get errorGoBlocked =>
      'The van or the driver is still on another trip, or may not drive any more.';

  @override
  String get errorGoChanged => 'This trip has changed. Please look again.';

  @override
  String get earnTitle => 'Earnings and payouts';

  @override
  String earnNext(String day) {
    return 'Next payout, $day';
  }

  @override
  String earnTo(String bank, String digits) {
    return 'To $bank, ending $digits';
  }

  @override
  String get earnNoBank =>
      'We can pay you only after your bank account is approved.';

  @override
  String get earnWaiting => 'Not paid out yet';

  @override
  String get earnWaitingHelp =>
      'A trip joins a payout when it is finished and the payment company has paid us. That can take 2 days.';

  @override
  String get earnNoneWaiting => 'No earnings are waiting.';

  @override
  String get earnEarlier => 'Payouts';

  @override
  String get earnNone => 'No payouts yet.';

  @override
  String get earnTrip => 'Trip';

  @override
  String get earnVan => 'Van';

  @override
  String get earnPaid => 'Passengers paid';

  @override
  String get earnCommission => 'Commission';

  @override
  String get earnMoved => 'Moved passengers';

  @override
  String get earnBefore => 'Brought forward';

  @override
  String get earnYouGet => 'You get';

  @override
  String get earnExpected => 'Expected';

  @override
  String get earnDay => 'Payout day';

  @override
  String get earnAmount => 'Amount';

  @override
  String get earnReference => 'Reference';

  @override
  String get earnState => 'State';

  @override
  String get earnStatement => 'Your statement';

  @override
  String get earnOpen => 'Statement';

  @override
  String earnOf(String day) {
    return 'Payout on $day';
  }

  @override
  String get earnTrips => 'Trips in this payout';

  @override
  String get earnTripOpen => 'Trip not finished';

  @override
  String get earnOnWay => 'Card money on its way';

  @override
  String get earnReady => 'Ready';

  @override
  String get payToApprove => 'Waits for approval';

  @override
  String get payNoAccount => 'Waits for a bank account';

  @override
  String get paySent => 'Sent to the bank';

  @override
  String get payDone => 'In your bank';

  @override
  String get payReturned => 'Returned by the bank';

  @override
  String get payOnHold => 'On hold';

  @override
  String payHeldNote(String day) {
    return 'Your payouts are on hold since $day. We are checking something first and will contact you. Your earnings are safe.';
  }

  @override
  String get payNextTime => 'Moves to the next payout';

  @override
  String get payNothing => 'Nothing to pay';

  @override
  String get errorPayoutNone => 'This payout does not exist.';

  @override
  String get earnLeaves => 'Departure';

  @override
  String get cashHow => 'How do you want to pay?';

  @override
  String get cashOnline => 'Pay online now';

  @override
  String get cashDriver => 'Cash to the driver';

  @override
  String cashWhen(String amount) {
    return 'Pay $amount when you board';
  }

  @override
  String get cashSame => 'The price is the same for card and cash.';

  @override
  String get cashBook => 'Book my seats';

  @override
  String get cashBookVan => 'Book this van';

  @override
  String get cashTick => 'Tick the box above to book';

  @override
  String cashBring(String amount) {
    return 'Bring $amount in cash';
  }

  @override
  String get cashPaid => 'Paid to the driver';

  @override
  String get cashLeft => 'Still to pay';

  @override
  String cashReceipt(String reference) {
    return 'Receipt $reference';
  }

  @override
  String get cashFare => 'Fare';

  @override
  String get cashNothing =>
      'You pay nothing, because you have not paid the driver yet.';

  @override
  String get cashCancel => 'Cancel the booking';

  @override
  String get cashSure => 'Cancel this trip?';

  @override
  String get cashRefuse => 'No, cancel my trip';

  @override
  String get cashNoTrip => 'No trip suits me, cancel my booking';

  @override
  String get cashSilent => 'If you do not answer, your booking is cancelled.';

  @override
  String get errorCashOff =>
      'Cash is not possible for this trip any more. Please pay online.';

  @override
  String get errorCashMany =>
      'You already have 3 open bookings with cash. Please pay online for this one.';

  @override
  String get cashTitle => 'Cash from passengers';

  @override
  String get cashFrom => 'Cash from passenger';

  @override
  String get cashDue => 'To collect';

  @override
  String get cashField => 'Amount you received, LKR';

  @override
  String get cashNow => 'Received now';

  @override
  String get cashDone => 'Collected';

  @override
  String get cashOpen => 'Still to collect';

  @override
  String get cashHelp =>
      'The passenger gets a receipt by SMS. The company sees that you hold this money. Its commission is taken from the company\'s next payout.';

  @override
  String cashGot(String amount) {
    return 'I received $amount';
  }

  @override
  String get cashLater => 'You can record cash when the trip has started.';

  @override
  String get errorCashMuch =>
      'That is more than this passenger still has to pay.';

  @override
  String get earnCash => 'Cash you already have';

  @override
  String get earnCashOpen => 'Cash not recorded yet';

  @override
  String get boardAboard => 'On board';

  @override
  String get boardWaiting => 'Waiting';

  @override
  String get boardMissed => 'Did not come';

  @override
  String boardCount(String count, String total) {
    return '$count of $total on board';
  }

  @override
  String get boardScan => 'Scan ticket';

  @override
  String get boardHold => 'Hold the passenger’s code inside the frame';

  @override
  String get boardType => 'Type the ticket number instead';

  @override
  String get boardNumber => 'Ticket number';

  @override
  String get boardCheck => 'Check the ticket';

  @override
  String get boardCamera =>
      'The camera cannot be used. Allow it in the settings of the phone, or type the number.';

  @override
  String get boardLater => 'You can check tickets once the trip has started.';

  @override
  String boardOff(String place) {
    return 'Gets off at $place.';
  }

  @override
  String get boardPaid => 'Fare paid online.';

  @override
  String get boardCash => 'Pays you in cash.';

  @override
  String get boardNext => 'Scan the next ticket';

  @override
  String get boardBack => 'Back to the list';

  @override
  String get boardNo => 'Do not board';

  @override
  String boardUsed(String time) {
    return 'This ticket was already used at $time. Ask the passenger to open their own ticket.';
  }

  @override
  String get boardOther => 'This ticket is for another trip.';

  @override
  String get boardEnded =>
      'This ticket is no longer valid. Ask the passenger to open the ticket in the app again.';

  @override
  String get boardUnknown => 'This is not one of our tickets.';

  @override
  String get boardAgain => 'Scan again';

  @override
  String get boardSomeone => 'A passenger did not come';

  @override
  String get boardWho => 'Who did not come?';

  @override
  String get boardMissedHelp =>
      'The passenger gets a message. Who has paid gets nothing back. Who wanted to pay in cash pays nothing, and the company earns nothing for it.';

  @override
  String get boardNoneLeft => 'Everybody is on board.';

  @override
  String get errorOnBoard => 'Somebody of this booking is already on board.';

  @override
  String get errorCashTaken => 'Cash was already taken from this passenger.';

  @override
  String get trackShow => 'Follow the van';

  @override
  String get trackTitle => 'Your van is on the way';

  @override
  String get trackWaiting =>
      'The trip has not started yet. The van appears here when the driver starts it.';

  @override
  String get trackNoPlace =>
      'The trip has started. We are waiting for the location of the van.';

  @override
  String get trackEnded => 'This trip has ended.';

  @override
  String trackSeconds(String seconds) {
    return 'Updated $seconds seconds ago';
  }

  @override
  String trackMinutes(String minutes) {
    return 'Updated $minutes minutes ago';
  }

  @override
  String trackArrives(String place) {
    return 'Arrives in $place';
  }

  @override
  String trackLate(String minutes) {
    return '$minutes min late';
  }

  @override
  String get trackOnTime => 'On time';

  @override
  String get trackEstimate =>
      'An estimate from the timetable and where the van is now. The line is not the exact road.';

  @override
  String trackMap(String from, String to) {
    return 'Map of the route from $from to $to';
  }

  @override
  String get shareFamily => 'Share my trip with family';

  @override
  String get shareTripHelp =>
      'Anybody with the link sees the van and its route until the trip ends. They do not see your name, phone or payment.';

  @override
  String get shareTripStart => 'Make a link';

  @override
  String get shareTripSend => 'Send the link';

  @override
  String get shareTripCopy => 'Copy the link';

  @override
  String get shareTripCopied => 'Copied';

  @override
  String get shareTripStop => 'Stop sharing';

  @override
  String get followGone => 'This link does not work any more.';

  @override
  String get followTitle => 'A trip somebody shared with you';

  @override
  String get gpsTitle => 'Share your location during this trip';

  @override
  String get gpsWhy => 'Your passengers see where the van is.';

  @override
  String get gpsStarts => 'Starts when you start the trip';

  @override
  String get gpsStops => 'Stops when you complete the trip';

  @override
  String get gpsNever => 'Never on between trips';

  @override
  String get gpsAllow => 'Allow and start the trip';

  @override
  String get gpsWithout => 'Start without the location';

  @override
  String get gpsOn => 'Sharing your location';

  @override
  String get gpsOff => 'Your passengers cannot see the van.';

  @override
  String get gpsTurnOn => 'Turn on the location';

  @override
  String get goDirections => 'Open directions in maps';

  @override
  String get alertsTitle => 'Notifications';

  @override
  String alertsNew(String count) {
    return '$count new';
  }

  @override
  String get alertsNone =>
      'No notifications yet. Here you see what happens with your trips.';

  @override
  String get alertsUnread => 'New';

  @override
  String get alertsNow => 'Now';

  @override
  String alertsMinutes(String count) {
    return '$count min';
  }

  @override
  String alertsHours(String count) {
    return '$count h';
  }

  @override
  String get alertsShort => 'Alerts';

  @override
  String get helpTitle => 'Help';

  @override
  String get helpEmergency => 'Emergency';

  @override
  String get helpEmergencyHelp =>
      'Call the police or an ambulance, and alert our team';

  @override
  String get helpPolice => 'Call the police, 119';

  @override
  String get helpAmbulance => 'Call an ambulance, 1990';

  @override
  String get helpAlertOnly => 'Alert our team without a call';

  @override
  String get helpCallFirst =>
      'In danger, always call first. Our team cannot replace the police or an ambulance.';

  @override
  String get helpAlerted => 'Our team has your alert.';

  @override
  String get helpAlertFailed => 'Our team did not get your alert. Please call.';

  @override
  String get helpAbout => 'What is it about?';

  @override
  String get helpWrite => 'Write to us';

  @override
  String get helpYours => 'Your messages';

  @override
  String get helpWhichTrip => 'Which trip?';

  @override
  String get helpNoTrip => 'None of my trips';

  @override
  String get helpText => 'What happened?';

  @override
  String get helpSend => 'Send';

  @override
  String get helpAnswer => 'Write again';

  @override
  String get helpTeam => 'Our team';

  @override
  String get helpYou => 'You';

  @override
  String get helpWaiting => 'We will answer';

  @override
  String get helpAnswered => 'Answered';

  @override
  String get helpClosed => 'Closed';

  @override
  String get helpClosedHelp =>
      'This conversation is closed. Write a new message if you need more help.';

  @override
  String get helpProblem => 'Report a problem';

  @override
  String get helpProblemHelp => 'Your company and our team are told at once.';

  @override
  String get helpMore => 'Add something, if you can';

  @override
  String get helpGet => 'Get help';

  @override
  String get topicEmergency => 'Emergency';

  @override
  String get topicBooking => 'My booking';

  @override
  String get topicPayment => 'A payment or refund';

  @override
  String get topicDriver => 'A driver or vehicle';

  @override
  String get topicLost => 'Something I left in the van';

  @override
  String get topicOther => 'Something else';

  @override
  String get topicBreakdown => 'Van broke down';

  @override
  String get topicLate => 'We will be late';

  @override
  String get topicMissed => 'Passenger did not come';

  @override
  String get topicRoad => 'Road is closed';

  @override
  String get topicCannotDrive => 'I can’t drive this trip';

  @override
  String get errorTooManyOpen =>
      'Please wait until we have answered your other messages.';

  @override
  String get refundComplaint => 'Decided after your complaint';

  @override
  String get refundTeam => 'Our team cancelled the booking';

  @override
  String earnComplaints(String amount) {
    return '$amount went back after a complaint';
  }

  @override
  String get vanRateTitle => 'How was your trip?';

  @override
  String get vanRateStars => 'Stars';

  @override
  String get vanRateStar1 => 'Very bad';

  @override
  String get vanRateStar2 => 'Bad';

  @override
  String get vanRateStar3 => 'OK';

  @override
  String get vanRateStar4 => 'Good';

  @override
  String get vanRateStar5 => 'Excellent';

  @override
  String get vanRateGood => 'What was good?';

  @override
  String get vanRateOnTime => 'On time';

  @override
  String get vanRateCleanVan => 'Clean van';

  @override
  String get vanRateSafeDriving => 'Safe driving';

  @override
  String get vanRateHelpfulDriver => 'Helpful driver';

  @override
  String get vanRateMore => 'Tell others more (optional)';

  @override
  String get vanRatePublic =>
      'Everybody can read this with your first name. You cannot change it later.';

  @override
  String get vanRateSend => 'Send rating';

  @override
  String get vanRateThis => 'Rate this trip';

  @override
  String get vanRateThanks => 'Thank you for your rating.';

  @override
  String get vanRateOver => 'This trip can no longer be rated.';

  @override
  String get vanRateNotYet => 'You can rate the trip when it is finished.';

  @override
  String vanRateOf5(String stars) {
    return '$stars of 5 stars';
  }

  @override
  String vanRateNew(String company) {
    return '$company, new owner';
  }

  @override
  String vanRateTrips(String average, String count) {
    return 'Rating $average, from $count trips';
  }

  @override
  String vanRateTrip(String average) {
    return 'Rating $average, from 1 trip';
  }

  @override
  String get vanRateSay => 'What passengers say';

  @override
  String get vanRateNone => 'Nobody has rated this company yet.';

  @override
  String get vanRateSomebody => 'A passenger';

  @override
  String companyStep(String step) {
    return 'Step $step of 3';
  }

  @override
  String get companyNextVan => 'Next: your van';

  @override
  String get companyNextBank => 'Next: your bank account';

  @override
  String get companySee => 'See my registration';

  @override
  String get companyReady =>
      'You can sell trips when your papers and van are approved. Payouts start when your bank account is approved.';

  @override
  String companyMe(String name) {
    return '$name (you) drives this van';
  }

  @override
  String get companyIDriveThis => 'I drive this van';

  @override
  String get companyOnWebsite =>
      'More drivers, seat layouts and daily services are on the company website.';

  @override
  String get companySell => 'Sell a trip';

  @override
  String get companyPutOnSale => 'Put it on sale';

  @override
  String get companyOnSale => 'The trip is on sale.';

  @override
  String get companySeatPays => 'Passenger pays for a seat';

  @override
  String get companySeatGet => 'You get for a seat';

  @override
  String get companyVanGet => 'You get for the full van';

  @override
  String get companyNewHire => 'New full van request';

  @override
  String companyFew(String sold, String count) {
    return 'Only $sold of $count seats sold';
  }

  @override
  String get companyRunOrMove => 'Run it, or move the passengers';

  @override
  String get companyNoMinimum =>
      'You can still run this trip. There is no minimum.';

  @override
  String get companyMoveSure =>
      'Move these passengers now? This cannot be taken back.';

  @override
  String get companyIfNeeded => 'if your van needs it';

  @override
  String get genderTitle => 'Woman or man?';

  @override
  String get genderWoman => 'Woman';

  @override
  String get genderMan => 'Man';

  @override
  String get genderNone => 'Prefer not to say';

  @override
  String get errorGender => 'Choose one.';

  @override
  String get hireWomen => 'How many are women (you can leave this empty)';

  @override
  String get hireMen => 'How many are men (you can leave this empty)';

  @override
  String get errorGroup =>
      'Women and men together cannot be more than the passengers.';

  @override
  String get privWomen => 'Women';

  @override
  String get privMen => 'Men';

  @override
  String get privNotStated => 'Not stated';

  @override
  String get privSeats => 'Booked seats';

  @override
  String get privBookings => 'Bookings';

  @override
  String get privHidden => 'Not released yet';

  @override
  String get privWaits =>
      'Names, phone numbers and places stay hidden until our team releases them.';

  @override
  String privFrom(String time) {
    return 'You see names, phone numbers and places from $time.';
  }

  @override
  String get changeLink => 'Move, hold or cancel';

  @override
  String get changeTitle => 'Change this booking';

  @override
  String get changeMove => 'Move my seats';

  @override
  String get changeMoveHelp => 'Another date or another van with free seats';

  @override
  String get changeHold => 'Hold my ticket';

  @override
  String get changeHoldHelp => 'Get a token now and choose a new date later';

  @override
  String get changeCancel => 'Cancel and get a refund';

  @override
  String changeCancelHelp(String percent) {
    return 'You get $percent% back now';
  }

  @override
  String changeMoveUntil(String time) {
    return 'You can move your seats until $time.';
  }

  @override
  String changeHoldUntil(String time) {
    return 'You can hold the ticket until $time.';
  }

  @override
  String changeEnded(String time) {
    return 'Ended at $time';
  }

  @override
  String get changeOff => 'Not possible at the moment';

  @override
  String get changeDate => 'New date';

  @override
  String get changeAnyDate => 'Show all dates';

  @override
  String changeVans(String count) {
    return 'Vans with space for $count';
  }

  @override
  String get changeNone =>
      'There is no van with enough free seats. Try another date.';

  @override
  String changeNewPrice(String count) {
    return 'Seats on the new van: $count';
  }

  @override
  String get changeTokenValue => 'Value of your token';

  @override
  String get changeGone =>
      'Your old seats go back on sale and your old tickets stop working.';

  @override
  String get changeSeats =>
      'Your seats are chosen for you. You see them on your new tickets.';

  @override
  String changeCap(String percent) {
    return 'If you cancel the new booking later, you get at most $percent% back.';
  }

  @override
  String get changeDo => 'Move my seats';

  @override
  String changePay(String amount) {
    return 'Pay $amount and move';
  }

  @override
  String get changeUse => 'Book with my token';

  @override
  String changeUsePay(String amount) {
    return 'Pay $amount and book';
  }

  @override
  String get changeDone => 'Your seats are moved';

  @override
  String changeNew(String reference) {
    return 'Your seats moved to booking $reference.';
  }

  @override
  String get changeNewShow => 'Show the new booking';

  @override
  String get changeCredit => 'Already paid';

  @override
  String get changeKeepOld => 'Until you pay, your old seats stay yours.';

  @override
  String get holdWhat => 'What happens';

  @override
  String get holdStep1 => 'You get a token number';

  @override
  String get holdStep1Help => 'Your seats go back on sale';

  @override
  String get holdStep2 => 'You choose a new date later';

  @override
  String get holdStep2Help => 'Any van with free seats on this route';

  @override
  String get holdStep3 => 'You enter the token';

  @override
  String get holdStep3Help => 'It pays for your seats';

  @override
  String holdTerms(String months) {
    return 'The token is valid for $months months. If the new trip costs more, you pay the rest. If it costs less, we send the rest back.';
  }

  @override
  String get holdNumber => 'Your token number';

  @override
  String get holdCopy => 'Copy the number';

  @override
  String get holdCopied => 'Copied';

  @override
  String get holdStatus => 'Status';

  @override
  String get holdHeld => 'On hold';

  @override
  String get holdUsed => 'Used';

  @override
  String get holdRefunded => 'Refunded';

  @override
  String get holdExpired => 'Time is over';

  @override
  String get holdUntil => 'Valid until';

  @override
  String get holdRoute => 'Route';

  @override
  String get holdSeats => 'Seats';

  @override
  String get holdValue => 'Value';

  @override
  String get holdOnce =>
      'We also send the number by SMS. It works once, and only with your account.';

  @override
  String get holdChoose => 'Choose a new date';

  @override
  String get holdExpiredHelp => 'Ask our team what is possible now.';

  @override
  String get holdMine => 'Held tickets';

  @override
  String get holdUseLink => 'Use a ticket token';

  @override
  String get holdUseTitle => 'Use my token';

  @override
  String get holdEnter => 'Token number';

  @override
  String get holdFind => 'Find vans';

  @override
  String get holdShow => 'Show the token';

  @override
  String get refundDifference => 'The new trip costs less';

  @override
  String get refundToken => 'The held ticket was paid out';

  @override
  String get errorChangeLate => 'It is too late to move or hold this ticket.';

  @override
  String get errorChangeOff => 'This is not possible at the moment.';

  @override
  String get errorChangePrice => 'The price has changed. Look at it again.';

  @override
  String get errorToken => 'We do not find this token in your account.';

  @override
  String get errorTokenUsed => 'This token was used already.';

  @override
  String get errorTokenOver => 'This token is no longer valid.';

  @override
  String get mineMoved => 'Moved';

  @override
  String get nicNumber => 'NIC number';

  @override
  String get nicHelp =>
      'You can leave this out. With this number our team can find your bookings when you call from another phone. We store it encrypted and show only the last characters.';

  @override
  String nicSaved(String ending) {
    return 'Saved, ending with $ending';
  }

  @override
  String get nicSave => 'Save the NIC number';

  @override
  String get nicRemove => 'Remove the NIC number';

  @override
  String get nicWrong => 'This is not a number of a Sri Lankan identity card.';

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
  String get tripSchedules => 'Trip schedules';

  @override
  String get tripTrips => 'Trips';

  @override
  String get tripReturnTrips => 'Return trips';

  @override
  String get tripNew => 'Create a return trip';

  @override
  String get tripWhere => 'Where and when';

  @override
  String get tripFrom => 'From';

  @override
  String get tripTo => 'To';

  @override
  String get tripDate => 'Date';

  @override
  String get tripLeaves => 'Leaves at';

  @override
  String get tripArrives => 'Arrives at';

  @override
  String tripEstimate(String time, String distance) {
    return 'Arrives about $time. $distance km by road. Enter a time if you know it better.';
  }

  @override
  String get tripEditStops => 'Edit stops';

  @override
  String get tripPickup => 'Pickup';

  @override
  String get tripDropoff => 'Drop-off';

  @override
  String tripPickupAt(String place, String time) {
    return 'Pickup: $place, $time';
  }

  @override
  String tripDropoffAt(String place, String time) {
    return 'Drop-off: $place, $time';
  }

  @override
  String get tripStopKind => 'Passengers';

  @override
  String get tripPlace => 'Place';

  @override
  String get tripTime => 'Time';

  @override
  String get tripAddPickup => 'Add a pickup';

  @override
  String get tripAddDropoff => 'Add a drop-off';

  @override
  String get tripPlainStops => 'Only start and end';

  @override
  String get tripOwnStop => 'Add your own stop, such as your office';

  @override
  String get tripOwnStopName => 'Name of the stop';

  @override
  String get tripOwnStopSave => 'Save stop';

  @override
  String get tripOwnStopSaved => 'Saved. You can choose it as a place now.';

  @override
  String get tripSell => 'Where do you want to sell it?';

  @override
  String get tripBoth => 'Both sections';

  @override
  String get tripBothHelp =>
      'The first confirmed booking decides: seats or the full van';

  @override
  String get tripSeatsOnly => 'Seat Reservation only';

  @override
  String get tripSeatsOnlyHelp => 'Passengers share the van';

  @override
  String get tripFullVan => 'Full van';

  @override
  String get tripFullVanOnly => 'Full Van Hire only';

  @override
  String get tripFullVanHelp => 'One group takes the van';

  @override
  String get tripSeatPrice => 'Price for a seat, LKR';

  @override
  String get tripVanPrice => 'Price for the full van, LKR';

  @override
  String get tripTransfers =>
      'Passengers from other companies can be moved to this trip';

  @override
  String get tripNote => 'Note for passengers';

  @override
  String get tripWhichVan => 'Which van?';

  @override
  String get tripTimesFirst =>
      'Choose the places, the date and the time first.';

  @override
  String tripVanSeats(String vehicle, String count) {
    return '$vehicle, $count seats';
  }

  @override
  String tripDriverFree(String name) {
    return 'Driver: $name, free at that time';
  }

  @override
  String get tripVanNotApproved => 'Not approved yet, or not in use';

  @override
  String get tripVanPapers => 'A paper ends before the trip does';

  @override
  String get tripDriverNotApproved => 'Not approved yet';

  @override
  String get tripDriverLicence => 'The licence ends before the trip does';

  @override
  String get tripBusy => 'Has another trip at that time';

  @override
  String get tripPreview => 'What passengers see';

  @override
  String get tripSeats => 'Seats';

  @override
  String get tripSeat => 'Seat';

  @override
  String get tripIfAll => 'If all seats sell';

  @override
  String get tripIfVan => 'If the van is hired';

  @override
  String tripCommission(String percent) {
    return 'Our commission, $percent%';
  }

  @override
  String get tripYouGet => 'You get';

  @override
  String get tripPublish => 'Publish trip';

  @override
  String get tripSave => 'Save for later';

  @override
  String get tripSavedOnly =>
      'The trip is saved as a draft, but it is not on sale.';

  @override
  String get tripComing => 'Coming up';

  @override
  String get tripOnRoad => 'On the road';

  @override
  String get tripFinished => 'Finished';

  @override
  String get tripCancelled => 'Cancelled';

  @override
  String get tripPaused => 'Paused';

  @override
  String get tripDraft => 'Draft';

  @override
  String get tripSoldOut => 'Sold out';

  @override
  String get tripNone => 'No trips here.';

  @override
  String get tripLeavesColumn => 'Leaves';

  @override
  String get tripRoute => 'Route';

  @override
  String get tripSeatsSold => 'Seats sold';

  @override
  String tripSold(String sold, String count) {
    return '$sold of $count';
  }

  @override
  String get tripType => 'Type';

  @override
  String get tripNext => 'Next trips';

  @override
  String get tripAll => 'All trips';

  @override
  String get tripEmpty => 'Returning empty?';

  @override
  String get tripEmptyHelp => 'Publish the way back and sell the seats.';

  @override
  String get tripDetails => 'Trip';

  @override
  String get tripReference => 'Reference';

  @override
  String get tripStops => 'Stops';

  @override
  String get tripDraftHelp =>
      'Nobody sees this trip yet, and the van is not reserved.';

  @override
  String get tripContinue => 'Continue and publish';

  @override
  String get tripChange => 'Change this trip';

  @override
  String get tripUnpublish => 'Take off sale and change';

  @override
  String get tripCancel => 'Cancel trip';

  @override
  String get tripCancelSure => 'Cancel this trip for good?';

  @override
  String get tripReason => 'Reason';

  @override
  String get tripOtherDriver => 'Another driver';

  @override
  String get tripReplace => 'Replace driver';

  @override
  String get tripReplaceHelp => 'Both drivers get a message.';

  @override
  String tripSchedulesFrom(String from, String until) {
    return 'Trip schedules, $from to $until';
  }

  @override
  String get tripScheduleTitle => 'Each van has its own schedule';

  @override
  String get tripScheduleRules => 'What the schedule checks';

  @override
  String get tripScheduleRulesHelp =>
      'Two vans can be on the road at the same time. One van, or one driver, cannot have two trips that overlap.';

  @override
  String get tripVanAndDriver => 'Van and driver';

  @override
  String get tripNotOnSale => 'Not on sale';

  @override
  String get tripDayOff => 'Day off';

  @override
  String get tripFree => 'Free';

  @override
  String get ownBack => 'Back';

  @override
  String get errorLeaveTrip =>
      'The driver has a trip on these days. Give it to another driver first.';

  @override
  String get errorAmount => 'Enter an amount, for example 4500.';

  @override
  String get errorTripVanBusy => 'This van has another trip at that time.';

  @override
  String get errorTripDriverBusy =>
      'This driver has another trip at that time.';

  @override
  String get errorTripDriver =>
      'Choose an approved driver who is free at that time.';

  @override
  String get errorTripVan =>
      'This van is not approved, or a paper ends before the trip does.';

  @override
  String get errorTripCompany =>
      'Your company must be approved before it can sell trips.';

  @override
  String get errorTripTimes =>
      'A trip starts in the future, at most 180 days ahead, and takes at most 36 hours.';

  @override
  String get errorTripStops =>
      'Check the stops. The first is a pickup, the last a drop-off, all times are within the trip, and each place comes once.';

  @override
  String get errorTripChanged => 'This trip has changed. Load the page again.';

  @override
  String get errorTripPassengers =>
      'Passengers have booked this trip, so it cannot be changed. You can cancel it, and they get the whole price back.';

  @override
  String get errorTripSamePlace => 'Choose two different places.';

  @override
  String get errorTripPlace => 'One of the places cannot be used any more.';

  @override
  String get errorTripStopExists =>
      'You have a stop with this name in this town already.';

  @override
  String get errorTripStopTown => 'Choose a town for the stop.';

  @override
  String get errorTripChooseVan => 'Choose a van.';

  @override
  String get errorTripIncomplete =>
      'Something is still missing. Check the marked fields.';

  @override
  String get serviceTitle => 'Daily services';

  @override
  String get serviceAdd => 'Add a daily service';

  @override
  String get serviceNew => 'New daily service';

  @override
  String get serviceNone =>
      'You have no daily service yet. Add one if a van drives the same route again and again.';

  @override
  String serviceName(String from, String to, String time) {
    return '$from to $to, $time';
  }

  @override
  String get serviceRunning => 'Running';

  @override
  String serviceRunsOn(String days) {
    return 'Runs on: $days';
  }

  @override
  String get serviceEveryDay => 'Every day';

  @override
  String serviceDaysAWeek(String count) {
    return '$count days a week';
  }

  @override
  String get serviceFirstDay => 'First day';

  @override
  String get serviceLastDay => 'Last day (if there is one)';

  @override
  String get serviceUsualVan => 'Usual vehicle';

  @override
  String get serviceTransfers =>
      'Passengers from other companies can be moved to these trips';

  @override
  String get serviceDriverNote =>
      'The main driver of the van drives. When that driver is not free, a backup driver takes the day.';

  @override
  String get serviceChangeNote =>
      'Changes apply to days with no bookings. Booked days stay as they are.';

  @override
  String get serviceStart => 'Start the service';

  @override
  String get serviceSave => 'Save changes';

  @override
  String get serviceSaved => 'Saved. The next days follow the new plan.';

  @override
  String get servicePause => 'Pause the service';

  @override
  String get serviceResume => 'Start again';

  @override
  String get serviceNextDays => 'Next days';

  @override
  String get serviceNoDays => 'No days on sale.';

  @override
  String get serviceDay => 'Day';

  @override
  String get serviceState => 'Status';

  @override
  String get serviceOpen => 'Open';

  @override
  String get serviceAsBefore => 'As before the change';

  @override
  String get serviceVanBusy => 'The van has another trip';

  @override
  String get serviceNoDriver => 'No driver of this van is free';

  @override
  String serviceAllDays(String count) {
    return 'All $count days';
  }

  @override
  String get serviceFewerDays => 'Fewer days';

  @override
  String get serviceTryAgain => 'Try the missing days again';

  @override
  String get errorServiceDays => 'Choose at least one day of the week.';

  @override
  String get errorServiceDates =>
      'The last day cannot be in the past or before the first day.';

  @override
  String get errorServiceDayFixed =>
      'A trip of a daily service stays on its day. Choose a time on the same day.';

  @override
  String get leadTitle => 'Full van hire';

  @override
  String get leadRequests => 'Requests';

  @override
  String get leadNone =>
      'No open requests that your vans could drive. New ones appear here.';

  @override
  String leadAnswerBy(String time) {
    return 'Answer by $time';
  }

  @override
  String get leadWhen => 'When';

  @override
  String leadBags(String count) {
    return 'Large bags: $count';
  }

  @override
  String get leadWants => 'Wants';

  @override
  String get leadDistance => 'Distance';

  @override
  String leadKm(String count) {
    return 'About $count km';
  }

  @override
  String get leadYourPrice => 'Your price';

  @override
  String get leadPrice => 'Price for the trip, LKR';

  @override
  String get leadWaiting => 'Waiting included, hours';

  @override
  String get leadExtraHour => 'Each extra hour, LKR';

  @override
  String leadGivesWay(String trip, String time) {
    return 'This van also sells seats: $trip, $time.';
  }

  @override
  String get leadGivesWayHelp =>
      'Nobody has booked yet. That seat trip pauses while this customer pays, and is removed when the hire is confirmed.';

  @override
  String get leadFuel => 'Fuel included';

  @override
  String get leadTolls => 'Tolls included';

  @override
  String get leadParking => 'Parking included';

  @override
  String get leadSend => 'Send price';

  @override
  String get leadDismiss => 'Not interested';

  @override
  String get leadNoVan =>
      'None of your vans and drivers is free for this trip.';

  @override
  String leadSent(String time) {
    return 'Price sent. The customer can accept it until $time.';
  }

  @override
  String get leadPaying => 'The customer accepted your price and is paying.';

  @override
  String get leadWon =>
      'The customer hired your van. The trip is in your list of trips.';

  @override
  String get leadLost => 'The customer did not take this price.';

  @override
  String get leadWithdraw => 'Take the price back';

  @override
  String get leadPillSent => 'Price sent';

  @override
  String get leadPillPaying => 'Being paid';

  @override
  String get leadPillWon => 'Hired';

  @override
  String get leadPillLost => 'Not taken';

  @override
  String get errorLeadAnswered =>
      'You have already sent a price for this trip.';

  @override
  String get errorLeadTaken =>
      'The customer is paying this price, so it cannot be taken back.';

  @override
  String get errorLeadWaiting => 'Enter a number from 0 to 12.';

  @override
  String get extraWhat => 'What is it for?';

  @override
  String get extraAmount => 'Amount, LKR';

  @override
  String get extraNote => 'Short note for the passenger';

  @override
  String get extraMust => 'The passenger must approve it. They pay in the app.';

  @override
  String get extraSend => 'Send to the passenger';

  @override
  String get extraBack => 'Take back';

  @override
  String get extraAsked => 'Waiting for the passenger';

  @override
  String get errorExtraInput =>
      'Choose what it is for and enter an amount and a short note.';

  @override
  String get errorExtraLate =>
      'Extra charges can be sent until one day after the arrival.';

  @override
  String get errorExtraMany =>
      'Wait until the passenger has answered the other charges.';

  @override
  String extraMost(String kind, String amount) {
    return '$kind, at most $amount';
  }

  @override
  String get errorExtraOff => 'Extra charges are switched off at the moment.';

  @override
  String get errorExtraKind => 'This kind of extra charge is not allowed.';

  @override
  String get errorExtraHigh =>
      'The amount is higher than allowed for this kind.';

  @override
  String get moveTitle => 'Move passengers to another van';

  @override
  String moveFrom(String company) {
    return 'Move passengers from $company';
  }

  @override
  String get moveWhich => 'Which van do they move to?';

  @override
  String moveTarget(String time, String sold, String seats, String free) {
    return 'Leaves $time. Sold: $sold of $seats. Free: $free.';
  }

  @override
  String moveNotPossible(String company, String free, String count) {
    return '$company cannot be chosen. Its free seats ($free) do not fit your passengers ($count).';
  }

  @override
  String get moveWho => 'Passengers who move';

  @override
  String get moveBooking => 'Booking';

  @override
  String get moveSeatNow => 'Seat now';

  @override
  String get moveSeatNew => 'New seat';

  @override
  String get moveFew => 'Few seats sold';

  @override
  String get moveMinimum => 'Smallest number to run';

  @override
  String get moveUntil => 'You can move them until';

  @override
  String moveUntilHelp(String hours) {
    return 'That is $hours hours before this trip leaves.';
  }

  @override
  String get moveHappens => 'What happens';

  @override
  String get moveWith => 'They travel with';

  @override
  String get moveExtra => 'Customers pay extra';

  @override
  String get moveGetMoved => 'You get if you move them';

  @override
  String get moveGetRuns => 'You get if the trip runs';

  @override
  String get moveTell =>
      'They get the new seats at once, with a message and a new ticket. They pay nothing more.';

  @override
  String moveTellBoth(String time) {
    return 'Until $time each passenger can choose another trip, or refuse and get a refund.';
  }

  @override
  String moveTellRefuse(String time) {
    return 'Until $time each passenger can refuse and get a refund.';
  }

  @override
  String moveTellOther(String time) {
    return 'Until $time each passenger can choose another trip.';
  }

  @override
  String get moveSilentTravel => 'No answer means they travel.';

  @override
  String get moveSilentRefund => 'No answer means they get a refund.';

  @override
  String moveButton(String count) {
    return 'Move passengers: $count';
  }

  @override
  String get moveRun => 'Run the trip as planned';

  @override
  String get moveLeave => 'Leave the trip as it is';

  @override
  String get moveDone =>
      'The passengers have seats in the other van and new tickets.';

  @override
  String moveOpen(String count) {
    return 'Not answered yet: $count';
  }

  @override
  String get moveAnswers => 'Answers';

  @override
  String get moveBefore => 'Before';

  @override
  String get moveNow => 'Now';

  @override
  String get moveAnswer => 'Answer';

  @override
  String moveCompanySeat(String company, String seat) {
    return '$company, seat $seat';
  }

  @override
  String get moveAccepted => 'Accepted';

  @override
  String moveCanRefuse(String time) {
    return 'Can answer until $time';
  }

  @override
  String get moveChoseOther => 'Chose another trip';

  @override
  String get moveRefused => 'Refused, gets a refund';

  @override
  String get moveNoAnswer => 'No answer';

  @override
  String get moveRules => 'What each answer does';

  @override
  String get moveYes => 'Yes';

  @override
  String get moveTravels => 'Travels in the new van';

  @override
  String get moveOther => 'Another trip';

  @override
  String get moveOtherMeans => 'Same route and date, no extra cost';

  @override
  String get moveRefund => 'Refund';

  @override
  String moveRefundMeans(String percent) {
    return '$percent% back';
  }

  @override
  String get moveClosed =>
      'This trip is closed. Its van and driver are free again.';

  @override
  String get moveOff => 'Moving passengers is not switched on yet.';

  @override
  String get moveNotOnSale =>
      'This trip is not on sale, so nobody can be moved.';

  @override
  String get moveNobody => 'Nobody has booked a seat on this trip.';

  @override
  String get moveTooLate =>
      'It is too late to move the passengers of this trip.';

  @override
  String get moveNoTrip =>
      'No other van on this route and day has enough free seats.';

  @override
  String get moveGetsOn => 'Gets on';

  @override
  String get moveYouReceive => 'You receive';

  @override
  String get moveMovedHere => 'Moved here';

  @override
  String get moveReceiveHelp =>
      'For a moved passenger you get your own seat price, or what is left after the first commission if that is less. We never take commission twice.';

  @override
  String tripCancelRefund(String count) {
    return 'Cancel this trip for good? Passengers: $count. They all get the whole price back, and you earn nothing from this trip.';
  }

  @override
  String get tripRun => 'Start and finish';

  @override
  String get tripRunHelp =>
      'The driver does this in the driver app. You can do it here if the driver cannot. You are paid only for finished trips.';

  @override
  String get tripStarted => 'Started';

  @override
  String get tripEnded => 'Finished';

  @override
  String get tripNotFinished => 'Not finished yet';

  @override
  String get earnDownload => 'Download report';

  @override
  String get earnBankLink => 'Go to my bank account';

  @override
  String get earnBankChange => 'Change account';

  @override
  String get earnReturnedHelp =>
      'The bank sent this money back. Please check your bank account. We send it again after that.';

  @override
  String get cashPill => 'Pays cash';

  @override
  String get cashTaken => 'Taken by';

  @override
  String get cashRecord => 'Record cash';

  @override
  String get cashRecordHelp =>
      'Your driver records cash in the driver app. Record it here only if that was not possible.';

  @override
  String get cashCorrect => 'Correct';

  @override
  String get cashCorrectHelp =>
      'This record no longer counts after that. The passenger gets a message. Then record the right amount.';

  @override
  String cashCorrectWhy(String receipt) {
    return 'Why is $receipt wrong?';
  }

  @override
  String get cashCorrectYes => 'Take back this record';

  @override
  String cashCorrected(String reason) {
    return 'Corrected: $reason';
  }

  @override
  String get errorCashReason => 'Say why the record is wrong.';

  @override
  String get errorCashSettled =>
      'This cash is already in a payout. Please ask for help.';

  @override
  String get cashShort =>
      'If the commission is more than the card money, the rest is taken from your next payout.';

  @override
  String get boardMissedYes => 'Yes, this passenger did not come';

  @override
  String get askedTitle => 'Question about a complaint';

  @override
  String get askedTeam => 'Our team';

  @override
  String get askedYou => 'You';

  @override
  String get askedReply => 'What happened from your side?';

  @override
  String get askedHelp => 'Only our team reads this, not the passenger.';

  @override
  String get askedClosed =>
      'This is decided. You have a notification if money goes back.';

  @override
  String get askedBooking => 'Booking';

  @override
  String get bookingsTitle => 'Bookings';

  @override
  String get bookingsEvery => 'Every booking and its money';

  @override
  String get bookingsNone => 'You have no bookings yet.';

  @override
  String get bookingsHelp =>
      'The passenger pays us. We keep the commission and send the rest to your bank after the trip. With cash, your driver has the fare and we take the commission off your next payout.';

  @override
  String get bookingsWho => 'Passenger';

  @override
  String bookingsSeats(String name, String count) {
    return '$name, seats: $count';
  }

  @override
  String bookingsVan(String name) {
    return '$name, full van';
  }

  @override
  String get bookingsAway => 'Moved to another company';

  @override
  String get bookingsCash => 'Cash';

  @override
  String get bookingsMore => 'Show older bookings';

  @override
  String get layoutChoose => 'Choose the seat layout';

  @override
  String get layoutStandard => 'Standard van';

  @override
  String get layoutStandardHelp => 'All passenger seats can be booked';

  @override
  String get layoutBus => 'Bus-style van';

  @override
  String get layoutBusHelp => 'The last row is unavailable';

  @override
  String get layoutNone => 'No seats, full van only';

  @override
  String get layoutNoneHelp =>
      'Only the front seat. Passengers hire the whole van';

  @override
  String get layoutCustom => 'Own layout';

  @override
  String get layoutCustomHelp =>
      'Save first, then place the seats and choose which are available';

  @override
  String layoutCounts(String open, String closed) {
    return '$open available, $closed unavailable';
  }

  @override
  String get layoutStartFrom => 'Start from';

  @override
  String get openSeatsTitle => 'Seats available on this trip';

  @override
  String get openSeatsHelp =>
      'Tap a seat to make it unavailable on this trip, or available again. The layout of the van stays the same.';

  @override
  String get openSeatsBookedStay => 'Booked seats stay as they are.';

  @override
  String get openSeatsAsVan => 'As in the van';

  @override
  String get openSeatsOwn => 'Chosen for this trip';

  @override
  String get openSeatsSave => 'Save the seats';

  @override
  String get openSeatsChoice => 'Seat choice';

  @override
  String get openSeatsPlan => 'Seat plan';

  @override
  String get seatsAvailable => 'Available seats';

  @override
  String get seatsUnavailable => 'Unavailable seats';

  @override
  String get seatsBooked => 'Booked seats';

  @override
  String get seatsHeld => 'Being paid for now';

  @override
  String get seatsLeft => 'Remaining seats';

  @override
  String get seatsNobody => 'none';

  @override
  String get errorSeatInUse =>
      'Somebody has booked or is booking one of these seats. It stays as it is.';

  @override
  String get errorSeatsChanged =>
      'The seats of the van have changed. Choose the seats of this trip again.';

  @override
  String get errorSeatsFixed =>
      'The seats of this trip cannot be changed any more.';

  @override
  String get errorNoSeatsOpen => 'At least one seat must stay available.';

  @override
  String get errorNoSeats =>
      'This van has no seats to sell one by one. Choose Full Van Hire only.';

  @override
  String get layoutCustomApp =>
      'Choose this, save, and place the seats on the company website';

  @override
  String get ownReviews => 'Reviews';

  @override
  String get ownReviewsAll => 'All reviews';

  @override
  String ownReviewsStars(String stars) {
    return '$stars stars';
  }

  @override
  String get ownReviewsLow => '3 stars or less';

  @override
  String get ownReviewsNewest => 'Newest first';

  @override
  String get ownReviewsNone => 'No reviews here yet.';

  @override
  String get ownReviewsNoComment => 'No comment';

  @override
  String get ownReviewsRating => 'Your rating';

  @override
  String get ownReviewsVans => 'For each van';

  @override
  String get ownReviewsHow => 'How reviews work';

  @override
  String get ownReviewsHowText =>
      'A passenger can write one review for each booking, after the trip. Customers see your rating when they choose a van. You cannot change or delete a review.';

  @override
  String get ownSettings => 'Settings';

  @override
  String get ownSettingsProfile => 'Company profile';

  @override
  String get ownSettingsName => 'Name customers see';

  @override
  String get ownSettingsNameHelp =>
      'Customers see the name on every trip and ticket. We checked it with your papers, so only our team can change it.';

  @override
  String get ownSettingsPhone => 'Contact number';

  @override
  String get ownSettingsPhoneHelp =>
      'Our team calls this number. Customers do not see it.';

  @override
  String get ownSettingsTell => 'Tell me about';

  @override
  String get ownSettingsBookings => 'A new booking or a cancelled one';

  @override
  String get ownSettingsFew => 'A trip with few bookings, the day before';

  @override
  String get ownSettingsHire => 'A new full van hire request';

  @override
  String get ownSettingsPapers => 'A paper or licence ends soon';

  @override
  String get ownSettingsReviews => 'A new review';

  @override
  String get ownSettingsAlways =>
      'Login codes and messages about payouts, emergencies, moved passengers and your bank account are always on.';

  @override
  String get ownSettingsPlatform => 'Set by the platform';

  @override
  String get ownSettingsCommission => 'Commission';

  @override
  String get ownSettingsRefund => 'Refund when a passenger cancels';

  @override
  String ownSettingsFrom(String hours, String percent) {
    return '$hours hours or more before departure: $percent%';
  }

  @override
  String ownSettingsLater(String percent) {
    return 'Later: $percent%';
  }

  @override
  String get ownSettingsRulesHelp =>
      'For new bookings. Bookings you already have keep the rules they were made under.';

  @override
  String get ownSettingsAccount => 'Your name, language and sign out';

  @override
  String ownTodoFew(String trip, String sold, String count) {
    return '$trip: only $sold of $count seats are sold';
  }

  @override
  String ownTodoHire(String count) {
    return 'Passengers wait for your price: $count';
  }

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

  @override
  String get rideMine => 'Trips with my car';

  @override
  String get rideNew => 'Create a trip';

  @override
  String get rideClosedOwner =>
      'Car Sharing is not open yet. Prepare your trips now and publish them when it opens.';

  @override
  String get rideNone => 'You have no trips yet.';

  @override
  String get rideWeekly => 'Weekly trips';

  @override
  String get rideWeeklyOne => 'Weekly trip';

  @override
  String get rideOften => 'How often?';

  @override
  String get rideOnce => 'One way';

  @override
  String get rideOnceHelp => 'Only this journey';

  @override
  String get rideReturn => 'With a return trip';

  @override
  String get rideReturnHelp => 'Two trips, booked separately';

  @override
  String get rideWeek => 'Every week';

  @override
  String get rideWeekHelp => 'The same days and time each week';

  @override
  String get rideBackDay => 'Return date';

  @override
  String get rideBackLeaves => 'Return leaves at';

  @override
  String get rideMonFri => 'Mon to Fri';

  @override
  String get rideSatSun => 'Sat and Sun';

  @override
  String get rideStops => 'Stops on the way';

  @override
  String rideStop(String number) {
    return 'Stop $number';
  }

  @override
  String get rideStopAdd => 'Add a stop';

  @override
  String get rideStopOn => 'People get on here';

  @override
  String get rideStopOff => 'People get off here';

  @override
  String get rideCar => 'Car';

  @override
  String get rideSeats => 'Seats you offer';

  @override
  String rideUpTo(String count) {
    return 'Up to $count';
  }

  @override
  String get rideDetour => 'Longest detour, km';

  @override
  String get rideBags => 'Bags for each person';

  @override
  String get rideBagKg => 'Weight of a bag, kg';

  @override
  String get rideWishes => 'Your wishes';

  @override
  String get rideOwnerWishes => 'The owner asks for';

  @override
  String get rideNoSmoking => 'No smoking';

  @override
  String get ridePets => 'Pets are welcome';

  @override
  String get rideQuiet => 'Quiet ride';

  @override
  String get rideWomen => 'Women passengers only';

  @override
  String get ridePrice => 'Your price for each seat';

  @override
  String get ridePriceHelp =>
      'Check the price before you publish the trip. It cannot be changed afterwards.';

  @override
  String get ridePriceFixed => 'After you pay, the price is fixed.';

  @override
  String get ridePricePlan =>
      'Days that were already published keep their price.';

  @override
  String get ridePublished => 'Published';

  @override
  String get rideDraftHelp =>
      'Passengers do not see this trip yet, and the car is not reserved.';

  @override
  String get rideEdit => 'Change the trip';

  @override
  String get rideSeatsSave => 'Change the seats';

  @override
  String get rideSkip => 'Skip this day';

  @override
  String get rideSkipSure => 'Skip this day? You cannot bring it back.';

  @override
  String get rideSkipped => 'You skip this day';

  @override
  String get rideEnd => 'End the weekly trip';

  @override
  String get rideEndSure =>
      'End this weekly trip? Its coming days go off sale.';

  @override
  String rideSeatsPrice(String count, String price) {
    return '$count seats, $price each';
  }

  @override
  String rideNotPublished(String reason) {
    return 'Not published: $reason';
  }

  @override
  String get rideSomebody => 'Passenger';

  @override
  String get errorRidePast => 'The departure is in the past.';

  @override
  String get errorRideClosed => 'Car Sharing is not open for this day yet.';

  @override
  String get errorRideOwner => 'You are not approved as a car owner yet.';

  @override
  String get errorRideCar => 'This car is not approved yet, or not in use.';

  @override
  String get errorRidePapers =>
      'The insurance or revenue licence of the car ends before the trip does.';

  @override
  String get errorRideDriver => 'Your driving licence is not approved yet.';

  @override
  String get errorRideLicence =>
      'Your driving licence ends before the trip does.';

  @override
  String get errorRideAway => 'You have a day off at that time.';

  @override
  String get errorRideBusy => 'You or this car have another trip at that time.';

  @override
  String get errorRideSeats => 'This car may not offer so many seats.';

  @override
  String get errorRideDetour => 'The detour is longer than allowed.';

  @override
  String get errorRideLow => 'The price is lower than allowed.';

  @override
  String get errorRideHigh => 'The price is higher than allowed.';

  @override
  String get errorRideBack => 'The way back starts after the arrival.';

  @override
  String get errorRideStops =>
      'Check the stops. They go in the order of travel, each place once, and people get on or off there.';

  @override
  String errorRideNumber(String from, String to) {
    return 'Enter a number from $from to $to.';
  }

  @override
  String get errorRideCarNone => 'Choose a car.';

  @override
  String get errorRideUnregistered =>
      'Send your registration as a car owner first.';

  @override
  String get rideTitle => 'Share a car on your route';

  @override
  String get rideFind => 'Find a car';

  @override
  String rideCount(String people, String count) {
    return 'Cars with room for $people: $count';
  }

  @override
  String get rideNoneFound => 'No cars with free seats on this day';

  @override
  String get rideNoneHelp => 'Try another day, or look for a van.';

  @override
  String get rideNoneFiltered => 'No car fits these filters';

  @override
  String get rideClosedTitle => 'Car Sharing opens soon';

  @override
  String get rideClosedHelp => 'You cannot book a car yet.';

  @override
  String get rideVanInstead => 'Book a van seat instead';

  @override
  String rideSeatsLeft(String free, String count) {
    return '$free of $count seats left';
  }

  @override
  String rideOwnerPhoto(String name) {
    return 'Photo of $name';
  }

  @override
  String get rideInCar => 'In the car';

  @override
  String rideSince(String date) {
    return 'Shares since $date';
  }

  @override
  String get rideCheckedByUs => 'Checked by us';

  @override
  String get rideCheckedList =>
      'Identity, driving licence, vehicle insurance and revenue licence';

  @override
  String get ridePrivate =>
      'This is a private car, not a taxi. The owner makes this journey anyway.';

  @override
  String rideBagsEach(String count) {
    return '$count for each person';
  }

  @override
  String rideBagsKg(String count, String kg) {
    return '$count for each person, $kg kg each';
  }

  @override
  String get rideLuggage => 'Luggage';

  @override
  String rideBackToAll(String day) {
    return 'All cars on $day';
  }

  @override
  String get rideGone =>
      'This trip cannot be booked any more. Look for another car.';

  @override
  String get rideKept => 'Not available';

  @override
  String get rideSeatFree => 'Available';

  @override
  String get rideSeatPending => 'Pending';

  @override
  String get rideSeatColours => 'What the colours mean';

  @override
  String get rideLadies => 'Seats for women';

  @override
  String get rideLadiesHelp =>
      'Tap a seat that only women may book. Tap it again to open it to everyone.';

  @override
  String get rideBook => 'Book these seats';

  @override
  String get rideHoldNote =>
      'Your seats are held for a few minutes while you pay.';

  @override
  String get rideAllWomenNeeded =>
      'This owner takes women only. Look for another car.';

  @override
  String get rideNames =>
      'The owner of this car sees only how many women and men travel. Our team shows the owner names, numbers and places before the trip.';

  @override
  String get rideFee => 'Service fee';

  @override
  String rideBookedCar(String plate, String owner) {
    return 'Car $plate, owner $owner';
  }

  @override
  String rideCallOwner(String phone) {
    return 'Call the owner: $phone';
  }

  @override
  String get rideTicket => 'Your ticket';

  @override
  String get rideTicketShow => 'Show my ticket';

  @override
  String get rideTicketHelp =>
      'Show this to the owner. It works once. Check the number plate before you get in.';

  @override
  String get rideBooked => 'My car rides';

  @override
  String get rideBookedNone => 'You have not booked a car yet.';

  @override
  String get rideVanTrips => 'Van bookings are in My trips';

  @override
  String rideSold(String booked, String count) {
    return '$booked of $count seats booked';
  }

  @override
  String get ridePeople => 'Passengers';

  @override
  String get ridePeopleNone => 'Nobody has paid for a seat yet.';

  @override
  String ridePaying(String count) {
    return 'Seats that somebody is paying for now: $count';
  }

  @override
  String get errorRideOwn => 'You cannot book a seat in your own car.';

  @override
  String get errorRideBarred =>
      'You cannot book shared cars at the moment. See the message from our team.';

  @override
  String get errorRidePrice =>
      'The price of this trip is different. Look at the trip again.';

  @override
  String get errorRideSold =>
      'Passengers have already booked more seats than this.';

  @override
  String get errorRideKept =>
      'Passengers have asked for this trip, so it stays as it is.';

  @override
  String get errorRidePaid =>
      'Somebody has just paid for a seat. Look at the trip again before you cancel it.';

  @override
  String get refundOwner => 'The trip was cancelled';

  @override
  String get rideRefundShow => 'See the refund';

  @override
  String get rideEarnTitle => 'Earnings with my car';

  @override
  String get rideEarnComing => 'Trips still to come';

  @override
  String get rideEarnDone => 'Trips that are over';

  @override
  String get rideEarnTrips => 'Trips';

  @override
  String get rideEarnNone => 'Nobody has paid for a seat yet.';

  @override
  String rideEarnLine(String seats, String fares, String commission) {
    return 'Paid seats: $seats. $fares, less $commission commission';
  }

  @override
  String get rideEarnApart =>
      'Car Sharing money is kept apart from van bookings.';

  @override
  String get rideEarnAll => 'See all payouts';

  @override
  String get rideRun => 'Your trip';

  @override
  String get rideRunHelp =>
      'Mark who gets on. Then start the trip. You are paid only for a trip that you have finished.';

  @override
  String get rideBoard => 'Has got on';

  @override
  String rideBoardWho(String name) {
    return '$name has got on';
  }

  @override
  String get rideTravelled => 'Travelled';

  @override
  String get rideAbsentHelp =>
      'Mark nobody if everybody came. Whoever did not come gets no money back.';

  @override
  String get rideStartSure =>
      'Start the trip now? Nobody can book or cancel after that.';

  @override
  String get rideDone => 'Trip finished';

  @override
  String get rideToFinish => 'Please finish this trip';

  @override
  String get errorTicketUsed => 'This ticket has already been checked.';

  @override
  String get errorTicketWrong => 'This is not a ticket for this trip.';

  @override
  String get errorTicketCancelled => 'This booking was cancelled.';

  @override
  String get errorBoarding =>
      'Tickets can be checked from one hour before departure until the trip is finished.';

  @override
  String get rideUndo => 'Not on board after all';

  @override
  String get rideCamera =>
      'The camera cannot be used. Allow it in the settings of the phone, or mark the passenger by name.';

  @override
  String get rideTrackShow => 'Follow the car';

  @override
  String get rideTrackTitle => 'Your car is on the way';

  @override
  String get rideTrackWaiting =>
      'The trip has not started yet. The car appears here when the owner starts it.';

  @override
  String get rideTrackNoPlace =>
      'The trip has started. We are waiting for the location of the car.';

  @override
  String rideTrackLeft(String km) {
    return 'About $km km left';
  }

  @override
  String get rideTrackOnly =>
      'You can see the car only while this trip is running. The time is an estimate, and the line is not the exact road.';

  @override
  String get rideShareHelp =>
      'Anybody with the link sees the car, its route and your first name until the trip ends. They do not see your phone or payment.';

  @override
  String rideFollowTitle(String name, String place) {
    return '$name is on the way to $place';
  }

  @override
  String get rideFollowOnly =>
      'This page closes when the trip ends or when the link is stopped. The time is an estimate, and the line is not the exact road.';

  @override
  String get rideNextStop => 'Next stop';

  @override
  String get rideKmLeft => 'Distance left';

  @override
  String rideKm(String km) {
    return 'About $km km';
  }

  @override
  String get rideArrives => 'Arrives about';

  @override
  String get rideOnlyDuring =>
      'Your place is shared only from start to finish of this trip.';

  @override
  String get rideSeen => 'Passengers can see you';

  @override
  String get rideUnseen =>
      'Your passengers cannot see the car yet. The Android app sends your place during the trip.';

  @override
  String get rideGpsWhy => 'Your passengers see where the car is.';

  @override
  String get rideGpsOff => 'Your passengers cannot see the car.';

  @override
  String get safeTitle => 'Safety';

  @override
  String get safeContactHelp =>
      'This person gets a text message with a link to your trip when you press the emergency button.';

  @override
  String get safeContactNone => 'Nobody yet. Add somebody you trust.';

  @override
  String get safeContactSaved => 'Saved';

  @override
  String get safeReport => 'Report or block';

  @override
  String get safeUnsafe => 'Unsafe driving';

  @override
  String get safeRude => 'Rude or threatening';

  @override
  String get safeCar => 'Different car or driver';

  @override
  String get safeMoney => 'Asked for more money';

  @override
  String get safeBlock =>
      'Block this person. You will not see each other’s trips.';

  @override
  String get safeBlockPaid => 'Seats that are paid stay booked.';

  @override
  String get safeSecret => 'This person does not see who reported them.';

  @override
  String get safeSend => 'Send report';

  @override
  String get safeOnlyBlock => 'Only block';

  @override
  String get safeBlocked => 'People you blocked';

  @override
  String get safeAllow => 'Allow again';

  @override
  String get safeTeam => 'Your report goes to our team.';

  @override
  String get safeShare => 'Share my trip';

  @override
  String get rateTitle => 'How was your ride?';

  @override
  String rateStars(String stars) {
    return '$stars of 5 stars';
  }

  @override
  String get rate1 => 'Very bad';

  @override
  String get rate2 => 'Bad';

  @override
  String get rate3 => 'OK';

  @override
  String get rate4 => 'Good';

  @override
  String get rate5 => 'Excellent';

  @override
  String get rateChoose => 'Choose 1 to 5 stars';

  @override
  String get rateMore => 'Tell others more, if you like';

  @override
  String get rateBoth =>
      'The other person also rates you. You both see the reviews after both are written, or after 7 days.';

  @override
  String get rateInstead => 'Report a problem instead';

  @override
  String get rateSend => 'Send review';

  @override
  String get rateRide => 'Rate this ride';

  @override
  String rateUntil(String time) {
    return 'You can rate until $time.';
  }

  @override
  String get rateMine => 'Your review';

  @override
  String get rateTheirs => 'What the other person wrote';

  @override
  String get rateTheirsNone =>
      'There is no review from the other person that you can see.';

  @override
  String get rateOver =>
      'This trip cannot be rated now. It is possible for 7 days after the trip.';

  @override
  String get rateWritten => 'You have already rated this trip.';

  @override
  String get rateReviews => 'Reviews';

  @override
  String rateFrom(String average, String count) {
    return '$average (reviews: $count)';
  }

  @override
  String get rateRating => 'Rating';

  @override
  String get rateNone => 'No reviews yet';

  @override
  String get rateTurn => 'Your turn';

  @override
  String rateWho(String name) {
    return 'Rate $name';
  }

  @override
  String get rateYours => 'Your rating';

  @override
  String get profileSee => 'See the owner and the reviews';

  @override
  String get profileFinished => 'Trips finished';

  @override
  String get profileCancelled => 'Cancelled by owner';

  @override
  String get profileBack => 'Back to the car';

  @override
  String get rideOffSale =>
      'We took this trip off sale. Passengers who have booked keep their seats.';

  @override
  String get rideStopped =>
      'We cancelled this trip. Passengers get everything back.';

  @override
  String get rideOffSalePill => 'Off sale';

  @override
  String get msgOwner => 'Contact the owner';

  @override
  String get msgPassenger => 'Contact the passenger';

  @override
  String msgCall(String phone) {
    return 'Call $phone';
  }

  @override
  String get msgHelp =>
      'You see each other\'s phone number only after booking, and only until the trip is finished.';

  @override
  String get msgNone => 'No messages yet';

  @override
  String get msgText => 'Message';

  @override
  String get errorMsgClosed => 'You cannot write to each other any more.';

  @override
  String get errorMsgMany =>
      'You have written very many messages. Please call.';

  @override
  String get askPlace => 'Another place';

  @override
  String get askPlaceLink => 'Ask for another place';

  @override
  String askPlaceHelp(String km) {
    return 'Ask the owner to stop at another place before you book. The way may get at most $km km longer.';
  }

  @override
  String get askPlaceOn => 'Get on there';

  @override
  String get askPlaceOff => 'Get off there';

  @override
  String get askPlaceSend => 'Ask the owner';

  @override
  String get askPlaceSent => 'Waiting for an answer';

  @override
  String get askPlaceYes => 'The car stops there';

  @override
  String get askPlaceNo => 'The owner said no';

  @override
  String askPlaceMore(String km, String minutes) {
    return 'About $km km and $minutes minutes more';
  }

  @override
  String get askPlaceUse => 'Book with this place';

  @override
  String get askPlaceOwner => 'Passengers ask for another place';

  @override
  String askPlaceWhoOn(String name) {
    return '$name wants to get on here';
  }

  @override
  String askPlaceWhoOff(String name) {
    return '$name wants to get off here';
  }

  @override
  String get askPlaceAdd => 'Add a place';

  @override
  String get askPlaceTimes => 'The times of the other stops stay as they are.';

  @override
  String get errorPlaceFar => 'This place is too far from the way of the car.';

  @override
  String get errorPlaceThere => 'The car already stops there.';

  @override
  String get errorPlaceAsked => 'You have already asked for this place.';

  @override
  String get errorPlaceMany => 'You can ask for three places on one trip.';

  @override
  String get errorPlaceAnswered => 'This request has an answer already.';

  @override
  String dashHello(String name) {
    return 'Hello, $name';
  }

  @override
  String get dashNext => 'Next trip';

  @override
  String get dashNone => 'No trip is planned yet.';

  @override
  String get dashPayout => 'Next payout';

  @override
  String dashPaperEnds(String paper, String day) {
    return '$paper ends on $day. Send the new one before that day.';
  }

  @override
  String dashPaperOver(String paper, String day) {
    return '$paper ended on $day. Send the new one now.';
  }

  @override
  String get rideDays => 'Days with cars';

  @override
  String rideDayCars(String count) {
    return 'Cars: $count';
  }

  @override
  String rideDayFrom(String price) {
    return 'from $price';
  }

  @override
  String get rideVia => 'Stop on the way, if you need one';

  @override
  String get rideViaRemove => 'Without this stop';

  @override
  String get rideBagsNeeded => 'Large bags';
}
