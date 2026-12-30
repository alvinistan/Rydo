import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Checkbox, FilledButton, TextField;
import 'package:mobile_core/mobile_core.dart';
import 'package:passenger_mobile/main.dart';
import 'package:passenger_mobile/seats/search.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

typedef Json = Map<String, Object?>;

const colombo = {'id': 'p1', 'nameEn': 'Colombo', 'nameTa': 'கொழும்பு', 'nameSi': 'කොළඹ'};
const jaffna = {'id': 'p2', 'nameEn': 'Jaffna', 'nameTa': 'யாழ்ப்பாணம்', 'nameSi': 'යාපනය'};

/// One van from Colombo to Jaffna, and the booking of one person.
class FakeBackend implements HttpClientAdapter {
  FakeBackend() {
    // Nine in the morning and five in the afternoon in Sri Lanka, two days from now.
    final day = Format.today().add(const Duration(days: 2));
    leaves = DateTime.utc(day.year, day.month, day.day, 3, 30);
  }

  late final DateTime leaves;
  final seatStates = {1: 'BOOKED', 2: 'HELD', 3: 'AVAILABLE', 4: 'AVAILABLE', 5: 'AVAILABLE'};
  final keys = <String>[];
  Json? booking;
  Json? accepted;
  bool refuseOnce = false;

  Json get _on => {'id': 's1', 'kind': 'PICKUP', 'at': leaves.toIso8601String(), 'place': colombo};
  Json get _off => {'id': 's2', 'kind': 'DROPOFF', 'at': leaves.add(const Duration(hours: 8)).toIso8601String(), 'place': jaffna};

  Json _offer(String id, {String product = 'RETURN_TRIP', bool ac = true, int price = 4800}) => {
    'id': id, 'product': product, 'vehicle': 'Toyota Hiace $id', 'brand': 'Toyota', 'categoryId': 'k1', 'company': 'Nila Travels',
    'airConditioned': ac, 'features': <Object?>[], 'seats': 5, 'freeSeats': 3, 'luggagePieces': 4, 'seatPrice': price, 'wholeVehiclePrice': 65000,
    'from': colombo, 'to': jaffna, 'pickup': _on, 'dropoff': _off, 'freeCancellationHours': 24, 'lateRefundPercent': 50,
  };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    await body?.drain<void>();
    final (status, answer) = _answer(options);
    return ResponseBody.fromString(jsonEncode(answer), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  (int, Object?) _answer(RequestOptions options) {
    final input = options.data is String ? jsonDecode(options.data as String) as Json : const <String, Object?>{};
    switch ((options.method, options.path.replaceFirst('/api/v1', ''))) {
      case (_, '/auth/refresh' || '/auth/otp/verify'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case (_, '/auth/otp/request'):
        return (202, {'resendAfterSeconds': 60, 'validForSeconds': 300});
      case (_, '/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
      case (_, '/me'):
        return (200, {'id': 'u1', 'fullName': 'Priya Test', 'phone': '+94771234567', 'locale': 'en', 'roles': ['PASSENGER']});
      case (_, '/places'):
        return (200, [
          for (final place in [colombo, jaffna]) {...place, 'areaEn': 'District', 'type': 'TOWN', 'latitude': 7, 'longitude': 80},
        ]);
      case (_, '/places/p1'):
        return (200, colombo);
      case (_, '/places/p2'):
        return (200, jaffna);
      case (_, '/vehicle-catalogue/categories'):
        return (200, [
          {'id': 'k1', 'code': 'STANDARD', 'name': 'Standard van', 'minPassengerSeats': 8, 'maxPassengerSeats': 10, 'sortOrder': 1, 'active': true},
        ]);
      case (_, '/vehicle-catalogue/features'):
        return (200, <Object?>[]);
      case (_, '/trips/search'):
        expect(options.queryParameters['from'], 'p1');
        return (200, [_offer('t1'), _offer('t2', product: 'SCHEDULED', ac: false, price: 3800)]);
      case (_, '/trips/t1/offer'):
        return (200, {
          'offer': _offer('t1'),
          'stops': [_on, _off],
          'seats': [
            for (final MapEntry(:key, :value) in seatStates.entries)
              {'seatNo': key, 'label': '$key', 'row': (key - 1) ~/ 3 + 1, 'column': (key - 1) % 3 + 1, 'ladies': key == 5, 'state': value},
          ],
        });
      case ('POST', '/bookings'):
        keys.add(options.headers['Idempotency-Key'] as String);
        if (refuseOnce) {
          refuseOnce = false;
          return (409, {'code': 'SEAT_TAKEN'});
        }
        booking = {
          'id': 'b1', 'reference': 'BK-TEST', 'tripId': input['tripId'], 'product': 'RETURN_TRIP', 'status': 'PENDING_PAYMENT',
          'company': 'Nila Travels', 'vehicle': 'Toyota Hiace', 'from': colombo, 'to': jaffna, 'pickup': _on, 'dropoff': _off,
          'departsAt': _on['at'], 'arrivesAt': _off['at'], 'createdAt': DateTime.now().toUtc().toIso8601String(),
          'heldUntil': DateTime.now().add(const Duration(minutes: 8)).toUtc().toIso8601String(), 'seatPrice': 4800, 'fare': 9600,
          'freeCancellationHours': 24, 'lateRefundPercent': 50,
          'passengers': [
            for (final person in input['passengers']! as List)
              {...person as Json, 'seat': '${person['seatNo']}'}..remove('woman'),
          ],
        };
        return (201, booking);
      case ('GET', '/bookings'):
        return (200, [?booking]);
      case ('GET', '/bookings/b1'):
        return (200, booking);
      case ('POST', '/bookings/b1/cancel'):
        return (200, booking!..['status'] = 'CANCELLED');
      case ('POST', '/payments/initialize'):
        accepted = input;
        return (200, {'id': 'y1', 'bookingId': 'b1', 'amount': 9600, 'status': 'INITIATED', 'test': true});
      case ('POST', '/payments/y1/test-result'):
        final paid = input['paid'] == true;
        if (paid) booking!.addAll({'status': 'CONFIRMED', 'registrationNumber': 'PY-1234', 'driver': 'S. Kumar'});
        return (200, {'id': 'y1', 'bookingId': 'b1', 'amount': 9600, 'status': paid ? 'SUCCESS' : 'FAILED', 'test': true});
      case ('GET', '/bookings/b1/tickets'):
        return (200, [
          for (final seat in [3, 4]) {'reference': 'TK-$seat', 'qr': 'secret-$seat', 'seatNo': seat, 'status': 'ISSUED'},
        ]);
    }
    fail('No answer for ${options.method} ${options.path}');
  }

  @override
  void close({bool force = false}) {}
}

class MemoryStore implements SessionStore {
  MemoryStore(this.token);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> save(String refreshToken) async => token = refreshToken;

  @override
  Future<void> clear() async => token = null;
}

void main() {
  late FakeBackend backend;

  Future<void> open(WidgetTester tester, {String? location, String language = 'en', bool loggedIn = true}) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final preferences = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
    await preferences.setString('language', language);
    final dio = Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend;
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          dioProvider.overrideWithValue(dio),
          sessionStoreProvider.overrideWithValue(MemoryStore(loggedIn ? 'refresh' : null)),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ends the timers of the open screens.
  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Finder button(String text) => find.widgetWithText(FilledButton, text);

  setUp(() => backend = FakeBackend());

  test('filters: any choice within a group, all groups together', () {
    TripOffer offer(String brand, {required bool ac}) =>
        TripOffer.fromJson(backend._offer('t', ac: ac)..['brand'] = brand);
    final filters = Filters()..brands.addAll(['Toyota', 'Nissan']);
    expect(filters.fits(offer('Nissan', ac: false)), isTrue);
    expect(filters.fits(offer('Suzuki', ac: true)), isFalse);
    filters.air.add(true);
    expect(filters.fits(offer('Nissan', ac: false)), isFalse);
    expect((filters..highest = 4000).fits(offer('Nissan', ac: true)), isFalse);
  });

  test('a new seat takes the place of the oldest', () {
    expect(pick([3, 4], 5, 2), [4, 5]);
    expect(pick([3, 4], 3, 2), [4]);
    expect(pick([3], 5, 1), [5]);
  });

  test('times are those of Sri Lanka, and no past day is searched', () {
    expect(Format.there(DateTime.utc(2026, 12, 30, 20)), DateTime(2026, 12, 31, 1, 30));
    expect(Search.read(const {'date': '2020-01-01', 'people': '99'}).day, Format.today());
    expect(Search.read(const {'people': '99'}).people, Search.mostPeople);
  });

  testWidgets('a passenger finds a van, chooses seats, logs in, pays and gets tickets', (tester) async {
    await open(tester, loggedIn: false);
    await tap(tester, button('Find seats'));
    expect(find.text('Choose two different places.'), findsOneWidget);
    for (final (field, place) in [('From', 'Colombo'), ('To', 'Jaffna')]) {
      await tap(tester, find.text(field));
      await tap(tester, find.text(place).last);
    }
    await tap(tester, find.byTooltip('Passengers: 2'));
    await tap(tester, button('Find seats'));

    expect(find.text('Colombo to Jaffna'), findsOneWidget);
    expect(find.text('Vans with room for 2: 2'), findsOneWidget);
    await tap(tester, find.text('AC'));
    expect(find.text('Vans with room for 2: 1'), findsOneWidget);
    await tap(tester, find.text('Toyota Hiace t1'));
    await tap(tester, button('Choose seats'));

    await tap(tester, find.bySemanticsLabel('Seat 1, Booked'));
    expect(find.text('No seat chosen'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Seat 3, Free'));
    await tap(tester, find.bySemanticsLabel('Seat 5, Ladies'));
    expect(find.text('LKR 9,600'), findsOneWidget);
    await tap(tester, button('Continue'));

    // Asked to log in only now, and then back at the same step.
    await tap(tester, button('Continue'));
    await tester.enterText(find.byType(TextField), '0771234567');
    await tap(tester, find.byType(FilledButton));
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tap(tester, find.byType(FilledButton));

    expect(find.text('Priya Test'), findsOneWidget);
    await tap(tester, button('Continue to payment'));
    expect(find.text("Enter the person's name."), findsNothing);
    expect(backend.keys, isEmpty);
    expect(find.textContaining('for a woman only'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(2), 'Anu Test');
    await tester.enterText(find.byType(TextField).at(3), '077 555 0187');
    await tap(tester, find.byType(Checkbox));

    // Somebody was faster. The next try is a new request.
    backend.refuseOnce = true;
    await tap(tester, button('Continue to payment'));
    expect(find.textContaining('not free any more'), findsOneWidget);
    await tap(tester, button('Continue to payment'));
    expect(backend.keys.toSet(), hasLength(2));

    expect(find.textContaining('Your seats are held for 7:'), findsOneWidget);
    expect(tester.widget<FilledButton>(button('Tick the box above to pay')).onPressed, isNull);
    await tap(tester, find.byType(Checkbox));
    await tap(tester, button('Pay LKR 9,600'));
    expect(backend.accepted?['transferNotice'], '2026-12');
    await tap(tester, find.text('Payment fails'));
    expect(find.textContaining('The payment did not work'), findsOneWidget);
    await tap(tester, button('Pay LKR 9,600'));
    await tap(tester, button('Payment works'));

    expect(find.text('Your seats are booked'), findsOneWidget);
    expect(find.text('Van PY-1234, driver S. Kumar'), findsOneWidget);
    await tap(tester, button('Show my tickets'));
    expect(find.byType(QrImageView), findsNWidgets(2));
    expect(find.text('Ready to board'), findsNWidgets(2));
    await close(tester);
  });

  testWidgets('seats can be given up, and the time can run out', (tester) async {
    await open(tester, location: '/trips/t1/people?people=1&seats=3&on=s1&off=s2');
    await tap(tester, button('Continue to payment'));
    await tap(tester, find.text('Give up these seats'));
    expect(find.text('My trips'), findsWidgets);
    expect(find.text('Cancelled'), findsOneWidget);

    backend.booking!.addAll({'status': 'PENDING_PAYMENT', 'heldUntil': DateTime.now().subtract(const Duration(seconds: 1)).toUtc().toIso8601String()});
    await open(tester, location: '/bookings/b1/pay');
    expect(find.text('Your time is over'), findsOneWidget);
    await tap(tester, button('Choose seats again'));
    expect(find.text('Trip details'), findsOneWidget);
    await close(tester);
  });

  testWidgets('own bookings are hidden without a login', (tester) async {
    await open(tester, location: '/my-trips', loggedIn: false);
    expect(find.byType(FilledButton), findsOneWidget);
    await close(tester);
  });

  testWidgets('every screen fits a small phone in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const query = 'from=p1&to=p2&people=2&on=s1&off=s2&seats=3,5';
    for (final language in ['en', 'ta', 'si']) {
      backend = FakeBackend();
      await open(tester, language: language, location: '/trips/t1/people?$query');
      final texts = lookupTexts(Locale(language));
      await tester.enterText(find.byType(TextField).at(2), 'Anu Test');
      await tester.enterText(find.byType(TextField).at(3), '0775550187');
      await tap(tester, find.byType(Checkbox));
      await tap(tester, button(texts.whoPay));
      expect(find.text(texts.payTitle), findsOneWidget);
      for (final path in ['/', '/trips?$query', '/trips/t1?$query', '/trips/t1/seats?$query', '/trips/t1/stops?$query', '/my-trips', '/bookings/b1', '/bookings/b1/tickets']) {
        await open(tester, language: language, location: path);
        expect(tester.takeException(), isNull, reason: '$language $path');
      }
      await open(tester, language: language, location: '/trips?$query');
      await tap(tester, find.text(texts.findFilters));
      expect(find.text(texts.findShow('2')), findsOneWidget);
    }
    await close(tester);
  });
}
