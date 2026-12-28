import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_core/src/app.dart';
import 'package:mobile_core/src/backend.dart';
import 'package:mobile_core/src/language.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Answers like the real backend, or fails like a phone without a connection.
class FakeBackend implements HttpClientAdapter {
  bool up = true;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (!up) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    final answer = options.path.contains('config')
        ? {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'}
        : {'status': 'UP'};
    return ResponseBody.fromString(jsonEncode(answer), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeBackend backend;
  late SharedPreferencesWithCache preferences;

  setUp(() async {
    backend = FakeBackend();
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    preferences = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
  });

  Future<void> open(WidgetTester tester, {String? location}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MobileApp(name: (t) => t.appDriver, welcome: (t) => t.driverWelcome);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('takes the brand from the backend and shows that it is connected', (tester) async {
    await open(tester);
    expect(find.text('Test Brand · Driver'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('says so when the backend is away, and recovers on retry', (tester) async {
    backend.up = false;
    await open(tester);
    expect(find.textContaining('Cannot reach the service'), findsOneWidget);
    backend.up = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Test Brand · Driver'), findsOneWidget);
  });

  testWidgets('changes and remembers the language', (tester) async {
    await open(tester);
    for (final (name, code, connected) in [('தமிழ்', 'ta', 'இணைக்கப்பட்டுள்ளது'), ('සිංහල', 'si', 'සම්බන්ධයි')]) {
      await tester.tap(find.byTooltip(lookupTexts(Locale(preferences.getString('language') ?? 'en')).language));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.text(connected), findsOneWidget);
      expect(preferences.getString('language'), code);
    }
  });

  testWidgets('shows a page for unknown addresses', (tester) async {
    await open(tester, location: '/nowhere');
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Go to the home page'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
  });

  test('picks the saved language, then the phone language, then English', () {
    expect(initialLocale('si', const [Locale('en')]), const Locale('si'));
    expect(initialLocale(null, const [Locale('fr'), Locale('ta', 'LK')]), const Locale('ta'));
    expect(initialLocale('xx', const [Locale('de')]), const Locale('en'));
  });

  test('a release build refuses an unencrypted address', () {
    expect(() => checkedBaseUrl('http://api.example', release: true), throwsStateError);
    expect(checkedBaseUrl('https://api.example', release: true), 'https://api.example');
  });
}
