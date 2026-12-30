import 'package:go_router/go_router.dart';
import 'package:mobile_core/mobile_core.dart';

import 'papers_card.dart';
import 'papers_screen.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appDriver,
  welcome: (texts) => texts.driverWelcome,
  member: const PapersCard(),
  routes: [GoRoute(path: '/papers', builder: (_, _) => const PapersScreen())],
);
