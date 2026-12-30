import 'package:go_router/go_router.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/parts.dart';
import '../seats/pay_screen.dart' show BookingLoader;
import '../seats/search.dart';
import '../seats/trip_screens.dart';
import 'ask_screen.dart';
import 'contact_screen.dart';
import 'extras.dart';
import 'quotes_screen.dart';
import 'van_screens.dart';

final hireRoutes = [
  GoRoute(
    path: '/bookings/:id/extras/:chargeId',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).extraTitle,
      child: BookingLoader(state.pathParameters['id']!, (booking) => ExtraScreen(booking, state.pathParameters['chargeId']!)),
    ),
  ),
  GoRoute(path: '/full-van', builder: (_, state) => VanListScreen(Search.read(state.uri.queryParameters))),
  GoRoute(
    path: '/full-van/:id',
    builder: (_, state) => TripLoader(state.pathParameters['id']!, van: true, (trip) => VanScreen(trip, state.uri.queryParameters)),
  ),
  GoRoute(
    path: '/full-van/:id/book',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).hireButton,
      child: TripLoader(state.pathParameters['id']!, van: true, (trip) => BookVanScreen(trip, state.uri.queryParameters)),
    ),
  ),
  GoRoute(
    path: '/hire',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).hireAskTitle,
      child: AskScreen(Search.read(state.uri.queryParameters)),
    ),
  ),
  GoRoute(
    path: '/hire/:id',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).hireAskTitle,
      child: RequestLoader(state.pathParameters['id']!, QuotesScreen.new),
    ),
  ),
  GoRoute(
    path: '/hire/:id/accept/:quoteId',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).hireButton,
      child: RequestLoader(state.pathParameters['id']!, (request) => AcceptScreen(request, state.pathParameters['quoteId']!)),
    ),
  ),
];
