import 'package:mobile_core/mobile_core.dart';

import 'alerts.dart';
import 'help/screens.dart';
import 'hire/routes.dart';
import 'rides/routes.dart';
import 'seats/home_screen.dart';
import 'seats/routes.dart';
import 'share/routes.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appPassenger,
  welcome: (texts) => texts.passengerWelcome,
  home: const PassengerHome(),
  alerts: passengerAlerts,
  help: '/help',
  identityNumber: true,
  routes: [...seatRoutes, ...hireRoutes, ...shareRoutes, ...rideRoutes, ...helpRoutes],
);
