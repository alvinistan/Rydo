import 'package:mobile_core/mobile_core.dart';

import 'share/routes.dart';
import 'share/share_card.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appPassenger,
  welcome: (texts) => texts.passengerWelcome,
  member: const ShareCard(),
  routes: shareRoutes,
);
