import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'booked_screens.dart';
import 'change_screens.dart';
import 'move_screens.dart';
import 'parts.dart';
import 'pay_screen.dart';
import 'people_screen.dart';
import 'rating_screens.dart';
import 'refund_screens.dart';
import 'results_screen.dart';
import 'search.dart';
import 'track_screen.dart';
import 'trip_screens.dart';

typedef _TripStep = Widget Function(TripOfferDetail trip, Map<String, String> query);

GoRoute _trip(String path, _TripStep step) => GoRoute(
  path: '/trips/:id$path',
  builder: (_, state) => TripLoader(state.pathParameters['id']!, (trip) => step(trip, state.uri.queryParameters)),
);

GoRoute _booking(String path, Widget Function(Booking booking) screen) => GoRoute(
  path: '/bookings/:id$path',
  builder: (context, state) =>
      MembersOnly(title: Texts.of(context).mineTitle, child: BookingLoader(state.pathParameters['id']!, screen)),
);

final seatRoutes = [
  GoRoute(
    path: '/trips',
    builder: (_, state) =>
        ResultsScreen(Search.read(state.uri.queryParameters), daily: state.uri.queryParameters.containsKey('daily')),
  ),
  _trip('', TripScreen.new),
  _trip('/seats', SeatsScreen.new),
  GoRoute(path: '/trips/:id/reviews', builder: (_, state) => ReviewsScreen(state.pathParameters['id']!)),
  _trip('/stops', StopsScreen.new),
  GoRoute(
    path: '/trips/:id/people',
    builder: (context, state) => MembersOnly(
      title: Texts.of(context).whoTitle,
      child: TripLoader(state.pathParameters['id']!, (trip) => PeopleScreen(trip, state.uri.queryParameters)),
    ),
  ),
  _booking('', BookedScreen.new),
  _booking('/cancel', CancelScreen.new),
  _booking('/change', ChangeScreen.new),
  _booking('/change/trips', MoveSeatsScreen.new),
  _booking('/hold', HoldScreen.new),
  _booking('/move', MovedScreen.new),
  _booking('/move/other', OtherTripScreen.new),
  _booking('/move/refuse', RefuseScreen.new),
  _booking('/pay', PayScreen.new),
  _booking('/rate', RateScreen.new),
  _booking('/tickets', TicketsScreen.new),
  _booking('/track', TrackScreen.new),
  GoRoute(
    path: '/tokens/:token',
    builder: (context, state) => MembersOnly(title: Texts.of(context).holdNumber, child: TokenScreen(state.pathParameters['token']!)),
  ),
  GoRoute(
    path: '/use-token',
    builder: (context, _) => MembersOnly(title: Texts.of(context).holdUseTitle, child: const EnterTokenScreen()),
  ),
  GoRoute(
    path: '/use-token/:token',
    builder: (context, state) => MembersOnly(title: Texts.of(context).holdUseTitle, child: UseTokenScreen(state.pathParameters['token']!)),
  ),
  GoRoute(
    path: '/my-trips',
    builder: (context, _) => MembersOnly(title: Texts.of(context).mineTitle, child: const MyTripsScreen()),
  ),
];
