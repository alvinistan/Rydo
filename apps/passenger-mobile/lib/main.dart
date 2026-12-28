import 'package:mobile_core/mobile_core.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appPassenger,
  welcome: (texts) => texts.passengerWelcome,
);
