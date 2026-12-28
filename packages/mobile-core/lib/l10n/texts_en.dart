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
}
