import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/parts.dart' show MembersOnly;
import '../seats/search.dart';
import 'form_screen.dart';
import 'my_rides_screen.dart';
import 'offer_screens.dart';
import 'ride_screen.dart';
import 'weekly_screen.dart';

GoRoute _own(String path, Widget Function(String id) screen) => GoRoute(
  path: path,
  builder: (context, state) => MembersOnly(title: Texts.of(context).rideMine, child: screen(state.pathParameters['id'] ?? '')),
);

final rideRoutes = [
  GoRoute(path: '/cars', builder: (_, state) => CarsScreen(Search.read(state.uri.queryParameters))),
  GoRoute(path: '/cars/:id', builder: (_, state) => CarOfferScreen(state.pathParameters['id']!, state.uri.queryParameters)),
  _own('/share/trips', (_) => const MyRidesScreen()),
  // Before the one with an id.
  _own('/share/trips/new', (_) => const RideFormScreen()),
  _own('/share/trips/:id', RideScreen.new),
  _own('/share/weekly/:id', WeeklyScreen.new),
];
