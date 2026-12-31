import 'package:mobile_core/mobile_core.dart';

import 'seats/home_screen.dart' show PassengerNavigation;

final passengerAlerts = Alerts(
  audience: const [NotificationAudience.passenger, NotificationAudience.carOwner],
  navigation: const PassengerNavigation(2),
  open: (alert) => switch (alert.link) {
    NotificationLink.booking => '/bookings/${alert.linkId}',
    NotificationLink.hireRequest => '/hire/${alert.linkId}',
    NotificationLink.carBookings => '/my-car-rides',
    NotificationLink.carOffers => alert.audience == NotificationAudience.carOwner ? '/share/offers' : '/car-offers',
    NotificationLink.carTrips => '/share/trips',
    NotificationLink.carReviews => '/share/reviews',
    NotificationLink.earnings => '/share/payouts',
    NotificationLink.carRegistration => '/share',
    NotificationLink.help => '/help/${alert.linkId}',
    _ => null,
  },
);
