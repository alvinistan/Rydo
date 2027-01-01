import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'boarding.dart';
import 'cash.dart';
import 'charges.dart';
import 'company/home.dart';
import 'company/move_screen.dart';
import 'company/registration.dart';
import 'company/requests.dart';
import 'company/seats_screen.dart';
import 'company/sell_screen.dart';
import 'earnings.dart';
import 'gps_screen.dart';
import 'help.dart';
import 'papers_card.dart';
import 'papers_screen.dart';
import 'trip_screen.dart';
import 'trips.dart';

void main() => startMobileApp(app);

final app = MobileApp(
  name: (texts) => texts.appDriver,
  welcome: (texts) => texts.driverWelcome,
  member: const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [OwnerCard(), TripList(), SizedBox(height: 24), EarningsCard(), PapersCard()]),
  alerts: Alerts(
    // An owner who drives has both in one place.
    audience: const [NotificationAudience.driver, NotificationAudience.company],
    // Single drivers and all trips of the company are only on its website.
    open: (alert) => switch (alert.link) {
      NotificationLink.driverTrip => '/trips/${alert.linkId}',
      NotificationLink.driverPapers => '/papers',
      NotificationLink.earnings => '/earnings',
      NotificationLink.hireLeads => '/company/requests/${alert.linkId}',
      NotificationLink.company => '/company/about',
      NotificationLink.bankAccount => '/company/bank',
      NotificationLink.vehicle => '/company/vans/${alert.linkId}',
      NotificationLink.help => '/help/${alert.linkId}',
      _ => null,
    },
  ),
  routes: [
    GoRoute(path: '/company', builder: (_, _) => const CompanyScreen()),
    GoRoute(path: '/company/about', builder: (_, _) => const AboutScreen()),
    GoRoute(path: '/company/new-van', builder: (_, _) => const NewVanScreen()),
    GoRoute(path: '/company/vans/:id', builder: (_, state) => VanScreen(state.pathParameters['id']!)),
    GoRoute(path: '/company/bank', builder: (_, _) => const BankScreen()),
    GoRoute(path: '/company/sell', builder: (_, _) => const SellScreen()),
    GoRoute(path: '/company/requests', builder: (_, _) => const RequestsScreen()),
    GoRoute(path: '/company/requests/:id', builder: (_, state) => RequestScreen(state.pathParameters['id']!)),
    GoRoute(path: '/company/trips/:id/move', builder: (_, state) => MoveScreen(state.pathParameters['id']!)),
    GoRoute(path: '/company/trips/:id/seats', builder: (_, state) => TripSeatsScreen(state.pathParameters['id']!)),
    GoRoute(path: '/papers', builder: (_, _) => const PapersScreen()),
    GoRoute(path: '/earnings', builder: (_, _) => const EarningsScreen()),
    GoRoute(path: '/earnings/:id', builder: (_, state) => PayoutScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id', builder: (_, state) => TripScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/help', builder: (_, state) => DriverHelpScreen(state.pathParameters['id']!)),
    GoRoute(
      path: '/trips/:id/help/:topic',
      builder: (_, state) => ReportProblemScreen.named(state.pathParameters['id']!, state.pathParameters['topic']!),
    ),
    GoRoute(path: '/help/:id', builder: (_, state) => HelpTicketScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/gps', builder: (_, state) => GpsScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/passengers', builder: (_, state) => PassengersScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/extra-charge', builder: (_, state) => ExtraChargeScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/scan', builder: (_, state) => ScanScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/missed', builder: (_, state) => MissedScreen(state.pathParameters['id']!)),
    GoRoute(path: '/trips/:id/cash', builder: (_, state) => CashScreen(state.pathParameters['id']!)),
    GoRoute(
      path: '/trips/:id/cash/:booking',
      builder: (_, state) => TakeCashScreen(state.pathParameters['id']!, state.pathParameters['booking']!),
    ),
  ],
);
