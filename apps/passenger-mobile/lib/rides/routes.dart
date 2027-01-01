import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/parts.dart' show MembersOnly;
import '../seats/search.dart';
import 'booking_screens.dart';
import 'car_track_screen.dart';
import 'contact_screen.dart';
import 'form_screen.dart';
import 'my_rides_screen.dart';
import 'offer_screens.dart';
import 'payout_screens.dart';
import 'place_screens.dart';
import 'price_screens.dart';
import 'refund_screens.dart';
import 'review_screens.dart';
import 'ride_screen.dart';
import 'safety_screens.dart';
import 'scan_screen.dart';
import 'weekly_screen.dart';

GoRoute _own(String path, Widget Function(String id) screen) => GoRoute(
  path: path,
  builder: (context, state) => MembersOnly(title: Texts.of(context).rideMine, child: screen(state.pathParameters['id'] ?? '')),
);

GoRoute _booked(String path, Widget Function(String id, Map<String, String> query) screen) => GoRoute(
  path: path,
  builder: (context, state) =>
      MembersOnly(title: Texts.of(context).rideBooked, child: screen(state.pathParameters['id'] ?? '', state.uri.queryParameters)),
);

final rideRoutes = [
  GoRoute(path: '/cars', builder: (_, state) => CarsScreen(Search.read(state.uri.queryParameters))),
  GoRoute(path: '/cars/:id', builder: (_, state) => CarOfferScreen(state.pathParameters['id']!, state.uri.queryParameters)),
  GoRoute(path: '/cars/:id/owner', builder: (_, state) => OwnerProfileScreen(state.pathParameters['id']!)),
  _booked('/cars/:id/book', CarCheckoutScreen.new),
  _booked('/cars/:id/offer', MakeOfferScreen.new),
  _booked('/cars/:id/place', AskPlaceScreen.new),
  _booked('/car-offers', (_, _) => const PriceOffersScreen(owner: false)),
  _booked('/car-offers/:id', (id, _) => PriceOfferScreen(id, owner: false)),
  _booked('/car-bookings/:id', (id, _) => CarBookingLoader(id, CarBookedScreen.new)),
  _booked('/car-bookings/:id/cancel', (id, _) => CarBookingLoader(id, CarCancelScreen.new)),
  _booked('/car-bookings/:id/track', (id, _) => CarTrackScreen(id)),
  _booked('/car-bookings/:id/safety', (id, _) => SafetyScreen(booking: id)),
  _booked('/car-bookings/:id/report', (id, _) => ReportScreen(id, owner: false)),
  _booked('/car-bookings/:id/messages', (id, _) => ContactScreen(id, owner: false)),
  _booked('/car-bookings/:id/rate', (id, _) => RateScreen(id, owner: false)),
  _booked('/car-bookings/:id/pay', (id, _) => CarBookingLoader(id, CarPayScreen.new)),
  _booked('/my-car-rides', (_, _) => const CarRidesScreen()),
  _own('/share/trips', (_) => const MyRidesScreen()),
  // Before the one with an id.
  _own('/share/trips/new', (_) => const RideFormScreen()),
  _own('/share/trips/:id', RideScreen.new),
  _own('/share/trips/:id/start', StartRideScreen.new),
  _own('/share/trips/:id/safety', (id) => SafetyScreen(trip: id)),
  _own('/share/report/:id', (id) => ReportScreen(id, owner: true)),
  _own('/share/trips/:id/scan', ScanTicketScreen.new),
  _own('/share/offers', (_) => const PriceOffersScreen(owner: true)),
  _own('/share/offers/:id', (id) => PriceOfferScreen(id, owner: true)),
  _own('/share/messages/:id', (id) => ContactScreen(id, owner: true)),
  _own('/share/reviews', (_) => const MyReviewsScreen()),
  _own('/share/reviews/:id', (id) => RateScreen(id, owner: true)),
  _own('/share/earnings', (_) => const EarningsScreen()),
  _own('/share/payouts', (_) => const PayoutsScreen()),
  _own('/share/payouts/:id', PayoutScreen.new),
  _own('/share/weekly/:id', WeeklyScreen.new),
];
