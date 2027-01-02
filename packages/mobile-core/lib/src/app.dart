import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/texts.dart';
import 'account_screen.dart';
import 'alerts.dart';
import 'backend.dart';
import 'home_screen.dart';
import 'language.dart';
import 'login_screen.dart';
import 'theme.dart';

/// What differs between the passenger and the driver app.
class MobileApp {
  const MobileApp({required this.name, required this.welcome, this.routes = const [], this.member, this.home, this.alerts, this.help, this.identityNumber = false});

  final String Function(Texts) name;
  final String Function(Texts) welcome;
  final List<RouteBase> routes;

  /// Shown on the home page to someone who is logged in.
  final Widget? member;

  /// Takes the place of the plain home page.
  final Widget? home;

  final Alerts? alerts;

  /// Where the account page leads for help.
  final String? help;

  /// Whether people can give their identity card number on the account page.
  final bool identityNumber;
}

Future<void> startMobileApp(MobileApp app) async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {LocaleNotifier.preferenceKey, onTheRoadKey}),
  );
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences)],
      child: MobileAppRoot(app),
    ),
  );
}

class MobileAppRoot extends ConsumerStatefulWidget {
  const MobileAppRoot(this.app, {super.key, this.initialLocation});

  final MobileApp app;
  final String? initialLocation;

  @override
  ConsumerState<MobileAppRoot> createState() => _MobileAppRootState();
}

class _MobileAppRootState extends ConsumerState<MobileAppRoot> {
  late final _router = GoRouter(
    initialLocation: widget.initialLocation,
    routes: [
      // The other screens lie on top of the home page, so that "back" never leaves the app from one of them.
      GoRoute(
        path: '/',
        builder: (_, _) => widget.app.home ?? HomeScreen(widget.app),
        routes: [
          GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
          GoRoute(path: '/account', builder: (_, _) => AccountScreen(help: widget.app.help, identityNumber: widget.app.identityNumber)),
          if (widget.app.alerts case final alerts?) GoRoute(path: '/alerts', builder: (_, _) => AlertsScreen(alerts)),
          ...widget.app.routes,
        ],
      ),
    ],
    errorBuilder: (_, _) => const NotFoundScreen(),
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = ref.watch(configProvider).value?.brandName;
    return MaterialApp.router(
      routerConfig: _router,
      theme: marketplaceTheme(),
      locale: ref.watch(localeProvider),
      supportedLocales: Texts.supportedLocales,
      localizationsDelegates: Texts.localizationsDelegates,
      onGenerateTitle: (context) => brand ?? widget.app.name(Texts.of(context)),
      debugShowCheckedModeBanner: false,
    );
  }
}
