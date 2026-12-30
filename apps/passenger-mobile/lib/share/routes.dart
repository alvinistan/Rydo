import 'package:go_router/go_router.dart';

import 'about_screen.dart';
import 'car_screen.dart';
import 'features_screen.dart';
import 'licence_screen.dart';
import 'share_screen.dart';

final shareRoutes = [
  GoRoute(path: '/share', builder: (_, _) => const ShareScreen()),
  GoRoute(path: '/share/about', builder: (_, _) => const AboutScreen()),
  GoRoute(path: '/share/licence', builder: (_, _) => const LicenceScreen()),
  GoRoute(path: '/share/cars/new', builder: (_, _) => const NewCarScreen()),
  GoRoute(path: '/share/cars/:id', builder: (_, state) => CarScreen(state.pathParameters['id']!)),
  GoRoute(path: '/share/cars/:id/features', builder: (_, state) => FeaturesScreen(state.pathParameters['id']!)),
];
