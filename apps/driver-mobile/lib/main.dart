import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'earnings.dart';
import 'papers_card.dart';
import 'papers_screen.dart';
import 'trip_screen.dart';
import 'trips.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appDriver,
  welcome: (texts) => texts.driverWelcome,
  member: const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [TripList(), SizedBox(height: 24), EarningsCard(), PapersCard()]),
  routes: [
    GoRoute(path: '/papers', builder: (_, _) => const PapersScreen()),
    GoRoute(path: '/earnings', builder: (_, _) => const EarningsScreen()),
    GoRoute(path: '/earnings/:id', builder: (_, state) => PayoutScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id', builder: (_, state) => TripScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/passengers', builder: (_, state) => PassengersScreen(state.pathParameters['id']!)),
  ],
);
