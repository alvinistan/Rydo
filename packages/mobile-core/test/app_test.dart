import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_core/src/dio.dart';
import 'package:mobile_core/src/language.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'accessible.dart';

/// Answers like the real backend, or fails like a phone without a connection.
class FakeBackend implements HttpClientAdapter {
  bool up = true;
  String validToken = 'access-1';
  final sent = <(String, Object?)>[];

  /// Answers of the login, as (status, body), or null for other requests.
  (int, Object?)? _login(RequestOptions options) {
    final body = options.data is String ? jsonDecode(options.data as String) as Map : const <String, Object?>{};
    final path = options.path.replaceFirst('/api/v1', '');
    if (path.startsWith('/auth/')) sent.add((path, body));
    switch (path) {
      case '/auth/otp/request':
        return (202, {'resendAfterSeconds': 60, 'validForSeconds': 300});
      case '/auth/otp/verify':
        return body['code'] == '123456'
            ? (200, {'next': 'DONE', 'accessToken': validToken, 'refreshToken': 'refresh-1'})
            : (401, {'code': 'CODE_WRONG'});
      case '/auth/refresh':
        return body['refreshToken'] == 'refresh-1'
            ? (200, {'next': 'DONE', 'accessToken': validToken, 'refreshToken': 'refresh-2'})
            : (401, {'code': 'SESSION_ENDED'});
      case '/auth/logout':
        return (204, null);
      case '/me/nic':
        sent.add((path, body));
        if (options.method == 'PUT' && body['nic'] == '123') return (422, {'code': 'NIC_WRONG'});
        return (200, {'id': 'u1', 'locale': 'en', 'roles': ['PASSENGER'], if (options.method == 'PUT') 'nicEnding': '123V'});
      case '/me':
        return options.headers['Authorization'] == 'Bearer $validToken'
            ? (200, {'id': 'u1', 'phone': '+94771234567', 'fullName': 'Kavitha', 'locale': 'ta', 'roles': ['PASSENGER']})
            : (401, {'code': 'UNAUTHENTICATED'});
    }
    return null;
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (!up) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    if (_login(options) case (final status, final body)) {
      return ResponseBody.fromString(body == null ? '' : jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });
    }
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

class MemoryStore implements SessionStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> save(String refreshToken) async => token = refreshToken;

  @override
  Future<void> clear() async => token = null;
}

void main() {
  late MemoryStore store;
  late FakeBackend backend;
  late SharedPreferencesWithCache preferences;

  setUp(() async {
    backend = FakeBackend();
    store = MemoryStore();
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    preferences = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
  });

  Future<void> open(WidgetTester tester, {String? location, bool identityNumber = false}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MobileApp(name: (t) => t.appDriver, welcome: (t) => t.driverWelcome, identityNumber: identityNumber);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          sessionStoreProvider.overrideWithValue(store),
          dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  testScreen('takes the brand from the backend and shows that it is connected', (tester) async {
    await open(tester);
    expect(find.text('Driver'), findsOneWidget);
    expect(find.bySemanticsLabel('Test Brand'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
  });

  testScreen('says so when the backend is away, and recovers on retry', (tester) async {
    backend.up = false;
    await open(tester);
    expect(find.textContaining('Cannot reach the service'), findsOneWidget);
    backend.up = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
  });

  testScreen('changes and remembers the language', (tester) async {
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

  testScreen('shows a page for unknown addresses', (tester) async {
    await open(tester, location: '/nowhere');
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Go to the home page'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
  });

  Future<void> logIn(WidgetTester tester, String code) async {
    await tester.tap(find.text('Sign in or register'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '077 123 4567');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), code);
    await tester.pump();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
  }

  testScreen('logs in with a code, keeps only the refresh token, and signs out', (tester) async {
    await open(tester);
    await logIn(tester, '123456');
    await tester.pumpAndSettle();
    expect(store.token, 'refresh-1');
    expect(backend.sent.first.$1, '/auth/otp/request');
    expect(backend.sent.first.$2, {'phone': '+94771234567', 'locale': 'en'});

    await tester.tap(find.text('My account'));
    await tester.pumpAndSettle();
    expect(find.text('Kavitha'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in or register'), findsOneWidget);
    expect(store.token, isNull);
    expect(backend.sent.last.$1, '/auth/logout');
    expect(backend.sent.last.$2, {'refreshToken': 'refresh-1'});
  });

  testScreen('a passenger gives the identity card number and removes it again', (tester) async {
    store.token = 'refresh-1';
    await open(tester, location: '/account', identityNumber: true);
    final field = find.widgetWithText(TextField, 'NIC number');
    Future<void> tap(String text) async {
      await tester.scrollUntilVisible(find.text(text), 100, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tester.scrollUntilVisible(field, 100, scrollable: find.byType(Scrollable).first);
    await tester.enterText(field, '123');
    await tap('Save the NIC number');
    expect(find.text('This is not a number of a Sri Lankan identity card.'), findsOneWidget);
    await tester.enterText(field, '901234123V');
    await tap('Save the NIC number');
    expect(backend.sent.last.$1, '/me/nic');
    expect(backend.sent.last.$2, {'nic': '901234123V'});
    expect(find.text('Saved, ending with 123V'), findsOneWidget);
    expect(find.textContaining('901234'), findsNothing);
    await tap('Remove the NIC number');
    expect(find.text('Saved, ending with 123V'), findsNothing);
  });

  testScreen('explains a wrong number and a wrong code', (tester) async {
    await open(tester, location: '/login');
    await tester.enterText(find.byType(TextField), '0112345678');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('077 123 4567'), findsOneWidget);
    expect(backend.sent, isEmpty);

    await tester.enterText(find.byType(TextField), '0771234567');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pump();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('The code is wrong or too old.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testScreen('takes up the session of the last visit', (tester) async {
    store.token = 'refresh-1';
    await open(tester);
    await tester.tap(find.text('My account'));
    await tester.pumpAndSettle();
    expect(find.text('+94771234567'), findsOneWidget);
    expect(store.token, 'refresh-2');
  });

  testScreen('asks for a new login when the session has ended, but not when the phone is offline', (tester) async {
    store.token = 'old';
    await open(tester);
    backend.up = false;
    await tester.tap(find.text('My account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot reach the service'), findsOneWidget);
    expect(store.token, 'old');

    backend.up = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(store.token, isNull);
    expect(find.text('Sign in or register'), findsOneWidget);
  });

  testScreen('the login fits in every language', (tester) async {
    for (final code in ['ta', 'si']) {
      await preferences.setString('language', code);
      await open(tester, location: '/login');
      expect(find.text(lookupTexts(Locale(code)).phoneTitle), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('reads the ways people write a mobile number', () {
    for (final text in ['077 123 4567', '771234567', '+94 (77) 123-4567', '0094771234567']) {
      expect(parseMobileNumber(text), '+94771234567');
    }
    expect(parseMobileNumber('0112345678'), isNull);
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
