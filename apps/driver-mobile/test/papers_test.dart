import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:driver_mobile/main.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, OutlinedButton, TextField;
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../packages/mobile-core/test/accessible.dart';

/// Keeps one driver, like the real backend does.
class FakeBackend implements HttpClientAdapter {
  bool invited = true;
  bool tokenEnds = false;
  bool startRefused = false;
  final List<Map<String, Object?>> trips = [];
  static const colombo = {'id': 'c', 'nameEn': 'Colombo', 'nameTa': 'கொழும்பு', 'nameSi': 'කොළඹ'};
  static const jaffna = {'id': 'j', 'nameEn': 'Jaffna', 'nameTa': 'யாழ்ப்பாணம்', 'nameSi': 'යාපනය'};
  late final String departs = DateTime.now().toUtc().add(const Duration(minutes: 30)).toIso8601String();
  late final String arrives = DateTime.now().toUtc().add(const Duration(hours: 8)).toIso8601String();

  final List<Map<String, Object?>> tickets = [];
  final List<String> called = [];

  Map<String, Object?> _ticket(Map<String, Object?> input) {
    final now = DateTime.now().toUtc().toIso8601String();
    tickets.add({
      'id': 'h1', 'reference': 'HP-TEST1', 'side': 'DRIVER', 'topic': input['topic'] ?? 'EMERGENCY', 'status': 'OPEN', 'tripId': input['tripId'], 'createdAt': now,
      'messages': [if (input['text'] != null) {'staff': false, 'text': input['text'], 'at': now}],
    });
    return tickets.last;
  }

  void addTrip({required Duration startsIn}) => trips.add({
    'id': 't1', 'reference': 'TR-TEST1', 'status': 'PUBLISHED', 'company': 'Test Travels', 'seats': 11, 'bookedSeats': 2, 'acknowledged': false,
    'vehicle': {'id': 'v1', 'registrationNumber': 'PE-0000', 'title': 'Toyota Hiace'}, 'from': colombo, 'to': jaffna, 'departsAt': departs,
    'arrivesAt': arrives, 'startsFrom': DateTime.now().toUtc().add(startsIn).toIso8601String(),
    'stops': [
      {'id': 's1', 'place': colombo, 'latitude': 6.93, 'longitude': 79.86, 'kind': 'PICKUP', 'at': departs},
      {'id': 's2', 'place': jaffna, 'latitude': 9.66, 'longitude': 80.01, 'kind': 'DROPOFF', 'at': arrives},
    ],
  });
  bool ownsCompany = false;
  late final Map<String, Object?> earning = {
    'tripId': 't1', 'from': colombo, 'to': jaffna, 'departsAt': departs, 'arrivesAt': arrives, 'registrationNumber': 'PE-0000', 'bookings': 9,
    'movedHere': 2, 'complaints': 0, 'customers': 36000, 'commission': 3600, 'moved': 8000, 'cash': 0, 'net': 40400, 'state': 'MONEY_ON_THE_WAY',
  };
  static const payout = {
    'id': 'p1', 'service': 'VAN', 'payoutOn': '2027-01-08', 'customers': 36000, 'commission': 3600, 'moved': 8000, 'cash': 4500, 'broughtForward': 4100, 'amount': 40000,
    'state': 'PAID', 'bank': 'Test Bank', 'accountEndsWith': '4821', 'reference': 'B-77',
  };
  late final Map<String, Object?> earnings = {
    'nextPayoutOn': '2027-01-15', 'nextAmount': 4320, 'broughtForward': 0, 'smallestPayout': 0, 'bank': 'Test Bank', 'accountEndsWith': '4821',
    'waiting': [{'trip': earning, 'expectedOn': '2027-01-15'}], 'payouts': [payout],
  };
  int uploads = 0;
  bool offline = false;
  final places = <Map<String, Object?>>[];
  bool paysCash = false;
  bool answerLost = false;
  final boarded = <String>{};
  bool missed = false;
  bool released = true;

  Map<String, Object?> get boarding => {
    'open': trips.single['status'] == 'IN_PROGRESS',
    'seats': [
      for (final (ticket, seat) in [('TK-AAAAAAA2', 'A1'), ('TK-AAAAAAA3', 'A2')])
        {'ticket': ticket, 'booking': 'BK-TEST1', 'seat': seat, 'cash': paysCash, 'missed': missed, if (boarded.contains(ticket)) 'boardedAt': departs},
    ],
  };
  final cashKeys = <String>[];
  bool hired = false;
  bool extras = false;
  final charges = <Map<String, Object?>>[];
  num collected = 0;

  Map<String, Object?> get cash => {
    'due': paysCash ? 9000 : 0, 'collected': collected, 'outstanding': paysCash ? 9000 - collected : 0,
    'mayCollect': trips.single['status'] == 'IN_PROGRESS',
    'passengers': [
      if (paysCash)
        {
          'booking': 'BK-TEST1', 'fullName': 'Priya S.', 'seats': 'A1, A2', 'due': 9000, 'collected': collected, 'outstanding': 9000 - collected,
          'taken': [if (collected > 0) {'reference': 'RC-TEST', 'amount': collected, 'at': departs}],
        },
    ],
  };
  final Map<String, Object?> driver = {
    'id': 'd1', 'company': 'Test Travels', 'joined': false, 'fullName': 'R. Nathan', 'phone': '+94771234567',
    'verificationStatus': 'DRAFT', 'state': 'AVAILABLE', 'leave': <Object?>[], 'documents': <Object?>[],
    'missing': ['LICENCE_FRONT', 'LICENCE_BACK', 'PHOTO'],
  };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    final sent = await body?.expand((part) => part).toList();
    final (status, answer) = _answer(options, sent ?? const []);
    return ResponseBody.fromString(jsonEncode(answer), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  (int, Object?) _answer(RequestOptions options, List<int> sent) {
    switch ((options.method, options.path)) {
      case (_, '/api/v1/auth/refresh'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case ('GET', '/api/v1/driver/profile'):
        return invited ? (200, driver) : (404, {'code': 'NOT_A_DRIVER'});
      case ('PUT', '/api/v1/driver/profile'):
        driver.addAll({...jsonDecode(options.data as String) as Map<String, Object?>, 'joined': true});
        return (200, driver);
      case ('POST', '/api/v1/driver/documents'):
        if (tokenEnds) {
          tokenEnds = false;
          return (401, {'code': 'UNAUTHENTICATED'});
        }
        expect(options.headers[Headers.contentTypeHeader], startsWith('multipart/form-data; boundary='));
        expect(latin1.decode(sent), allOf(contains('name="file"'), contains('picture-bytes')));
        final document = {
          'id': 'p${++uploads}', 'type': options.queryParameters['type'], 'status': 'PENDING', 'contentType': 'image/jpeg',
          'sentAt': '2026-12-30T10:00:00Z', 'expiresOn': ?options.queryParameters['expiresOn'],
        };
        (driver['documents']! as List).add(document);
        driver['missing'] = [...driver['missing']! as List]..remove(document['type']);
        return (201, document);
      case ('POST', '/api/v1/driver/submit'):
        driver['verificationStatus'] = 'PENDING';
        return (200, driver);
      case ('GET', '/api/v1/driver/trips'):
        return (200, trips);
      case ('GET', '/api/v1/driver/trips/t1/passenger-summary'):
        return (200, {
          'status': released ? 'MANUALLY_RELEASED' : 'SCHEDULED', 'shown': released, if (!released) 'releasesAt': departs,
          'bookings': 1, 'seats': 2, 'passengers': hired ? 8 : 2, 'women': 1, 'men': hired ? 6 : 1, 'notStated': hired ? 1 : 0,
        });
      case ('GET', '/api/v1/driver/trips/t1/passengers'):
        if (!released) {
          final rides = trips.single['status'] == 'IN_PROGRESS';
          return (200, [if (rides) for (final seat in ['A1', 'A2']) {'booking': 'BK-TEST1', 'seat': seat, 'people': 1}]);
        }
        return (200, [
          for (final (seat, name) in hired ? [(null, 'Priya S.')] : [('A1', 'Priya S.'), ('A2', 'Kamal P.')])
            {
              'booking': 'BK-TEST1', 'seat': ?seat, 'people': hired ? 8 : 1, 'fullName': name, 'phone': '+94775550142',
              'pickup': {'place': colombo, 'at': departs}, 'dropoff': {'place': jaffna, 'at': arrives},
            },
        ]);
      case ('GET', '/api/v1/driver/trips/t1'):
        return (200, trips.single);
      case ('POST', '/api/v1/driver/trips/t1/acknowledge'):
        trips.single['acknowledged'] = true;
        return (200, trips.single);
      case ('POST', '/api/v1/driver/trips/t1/start'):
        if (startRefused) return (409, {'code': 'TRIP_CANNOT_START'});
        trips.single['status'] = 'IN_PROGRESS';
        return (200, trips.single);
      case ('POST', '/api/v1/driver/trips/t1/complete'):
        trips.single['status'] = 'COMPLETED';
        return (200, trips.single);
      case ('POST', '/api/v1/driver/trips/t1/location'):
        if (offline) throw DioException.connectionError(requestOptions: options, reason: 'offline');
        if (trips.single['status'] != 'IN_PROGRESS') return (409, {'code': 'TRIP_NOT_STARTED'});
        places.addAll(((jsonDecode(options.data as String) as Map<String, Object?>)['points']! as List).cast());
        return (200, {'nextInSeconds': 0});
      case ('GET', '/api/v1/driver/trips/t1/boarding'):
        return (200, boarding);
      case ('POST', '/api/v1/driver/trips/t1/boarding'):
        final ticket = (jsonDecode(options.data as String) as Map<String, Object?>)['ticket']! as String;
        final seats = boarding['seats']! as List<Map<String, Object?>>;
        final known = seats.any((seat) => seat['ticket'] == ticket);
        final result = !known ? (ticket == 'T1.other' ? 'WRONG_TRIP' : 'UNKNOWN') : boarded.add(ticket) ? 'BOARDED' : 'ALREADY_BOARDED';
        if (known) missed = false;
        final now = boarding;
        final seat = (now['seats']! as List<Map<String, Object?>>).where((one) => one['ticket'] == ticket).firstOrNull;
        return (200, {'result': result, 'seat': ?seat, 'boarding': now});
      case ('DELETE', '/api/v1/driver/trips/t1/boarding/TK-AAAAAAA2'):
        boarded.remove('TK-AAAAAAA2');
        return (200, boarding);
      case ('POST', '/api/v1/driver/trips/t1/missed'):
        missed = true;
        return (200, boarding);
      case ('GET', '/api/v1/help'):
        expect(options.queryParameters['side'], 'DRIVER');
        return (200, tickets);
      case ('GET', '/api/v1/help/h1'):
        return (200, tickets.last);
      case ('POST', '/api/v1/help'):
        return (201, _ticket(jsonDecode(options.data as String) as Map<String, Object?>));
      case ('POST', '/api/v1/help/emergency'):
        return (200, _ticket(jsonDecode(options.data as String) as Map<String, Object?>));
      case ('GET', '/api/v1/driver/trips/t1/cash'):
        return (200, cash);
      case ('POST', '/api/v1/driver/trips/t1/cash'):
        final input = jsonDecode(options.data as String) as Map<String, Object?>;
        final known = cashKeys.contains(input['id']);
        cashKeys.add(input['id']! as String);
        if (!known) collected += input['amount']! as num;
        if (answerLost) {
          answerLost = false;
          throw DioException.connectionError(requestOptions: options, reason: 'lost');
        }
        return (200, cash);
      case ('GET', '/api/v1/trips/t1/additional-charges/settings'):
        return (200, {
          'enabled': extras,
          'kinds': [
            if (extras)
              for (final type in ['WAITING', 'EXTRA_STOP']) {'type': type, 'maximum': 1500},
          ],
        });
      case ('GET', '/api/v1/driver/trips/t1/additional-charges'):
        return (200, charges);
      case ('POST', '/api/v1/driver/trips/t1/additional-charges'):
        final input = jsonDecode(options.data as String) as Map<String, Object?>;
        charges.add({...input, 'id': 'x1', 'bookingId': 'b1', 'status': 'PENDING_APPROVAL', 'createdAt': departs});
        return (201, charges.last);
      case ('GET', '/api/v1/owner/earnings'):
        return ownsCompany ? (200, earnings) : (404, {'code': 'NO_COMPANY'});
      case ('GET', '/api/v1/owner/earnings/p1'):
        return (200, {'payout': payout, 'trips': [earning]});
      case (_, '/api/v1/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
    }
    return (200, {'status': 'UP'});
  }

  @override
  void close({bool force = false}) {}
}

class LoggedIn implements SessionStore {
  @override
  Future<String?> read() async => 'refresh';

  @override
  Future<void> save(String refreshToken) async {}

  @override
  Future<void> clear() async {}
}

class FakeCamera extends ImagePickerPlatform {
  ImageSource? used;

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async {
    used = source;
    return XFile.fromData(utf8.encode('picture-bytes'));
  }
}

class FakeGps implements Gps {
  bool granted = true;
  bool grants = true;
  StreamController<Fix>? sky;

  bool get watched => sky?.hasListener ?? false;

  @override
  Future<bool> allowed() async => granted;

  @override
  Future<bool> ask() async => granted = grants;

  @override
  Stream<Fix> fixes(Texts texts) => (sky = StreamController()).stream;
}

void main() {
  late FakeGps gps;
  late FakeBackend backend;
  late FakeCamera camera;

  Future<void> open(WidgetTester tester, {String? location, String language = 'en'}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({'language': language});
    final preferences = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          sessionStoreProvider.overrideWithValue(LoggedIn()),
          gpsProvider.overrideWithValue(gps),
          callProvider.overrideWithValue((number) async => backend.called.add(number)),
          dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = FakeBackend();
    gps = FakeGps();
    ImagePickerPlatform.instance = camera = FakeCamera();
  });

  Future<void> tap(WidgetTester tester, Finder what) async {
    // A list builds only what is near the screen.
    if (what.evaluate().isEmpty) await tester.scrollUntilVisible(what, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  testScreen('tells a driver without a company what to do', (tester) async {
    backend.invited = false;
    await open(tester);
    expect(find.text('No company has added this number yet'), findsOneWidget);
  });

  testScreen('joins the company, sends the papers and asks for the check', (tester) async {
    await open(tester);
    expect(find.text('Test Travels added you'), findsOneWidget);
    await tap(tester, find.text('Join'));

    await tap(tester, find.text('Join'));
    expect(find.text('Enter the number as printed on the licence.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'b 0000-000');
    await tap(tester, find.text('Join'));
    expect(backend.driver['licenceNumber'], 'B0000000');
    expect(find.text('Needed'), findsNWidgets(3));

    // The access token runs out during the first upload. The photo is sent once more by itself.
    backend.tokenEnds = true;
    await tap(tester, find.bySemanticsLabel('Upload: Driving licence, front'));
    await tap(tester, find.text('${DateTime.now().day}'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Take a photo'));
    expect(camera.used, ImageSource.camera);
    final today = DateTime.now().toIso8601String().substring(0, 10);
    expect((backend.driver['documents']! as List).single, containsPair('expiresOn', today));

    for (final paper in ['Driving licence, back', 'Your photo']) {
      await tap(tester, find.bySemanticsLabel('Upload: $paper'));
      await tap(tester, find.text('Choose a photo'));
    }
    expect(find.text('Received'), findsNWidgets(3));
    await tap(tester, find.text('Send for checking'));
    expect(backend.driver['verificationStatus'], 'PENDING');
    expect(find.textContaining('You can drive when they are approved'), findsOneWidget);
    expect(find.text('Send a new one'), findsNothing);
    await tester.scrollUntilVisible(find.text('Being checked'), -200, scrollable: find.byType(Scrollable).first);
  });

  testScreen('shows money only to a driver who owns the company', (tester) async {
    await open(tester);
    expect(find.text('Earnings and payouts'), findsNothing);

    backend.ownsCompany = true;
    await open(tester);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Earnings and payouts'));
    expect(find.text('LKR 4,320'), findsOneWidget);
    expect(find.text('To Test Bank, ending 4821'), findsOneWidget);
    expect(find.text('LKR 40,400'), findsOneWidget);
    expect(find.textContaining('Card money on its way'), findsOneWidget);
    await tap(tester, find.text('In your bank'));
    expect(find.text('LKR 40,000'), findsOneWidget);
    expect(find.text('B-77'), findsOneWidget);
    expect(find.text('Cash you already have'), findsOneWidget);

    for (final locale in Texts.supportedLocales) {
      for (final path in ['/', '/earnings', '/earnings/p1']) {
        await open(tester, location: path, language: locale.languageCode);
        await checkScreen(tester, '$path ${locale.languageCode}');
      }
    }
  });

  testScreen('shows what must be corrected, in every language on a small phone', (tester) async {
    backend.driver.addAll({
      'joined': true, 'licenceNumber': 'B0000000', 'verificationStatus': 'MORE_INFO', 'message': 'The photo is dark.',
      'leave': [{'id': 'l1', 'from': '2027-01-04', 'to': '2027-01-06'}],
      'documents': [{'id': 'p1', 'type': 'PHOTO', 'status': 'REJECTED', 'contentType': 'image/jpeg', 'sentAt': '2026-12-30T10:00:00Z'}],
    });
    for (final locale in Texts.supportedLocales) {
      await open(tester, location: '/papers', language: locale.languageCode);
      expect(find.text('The photo is dark.'), findsOneWidget);
      final texts = lookupTexts(locale);
      await tester.scrollUntilVisible(find.text(texts.paperRejected), 200, scrollable: find.byType(Scrollable).first);
      await tester.scrollUntilVisible(find.text(texts.driverJoinNote), 200, scrollable: find.byType(Scrollable).first);
    }
  });

  testScreen('accepts, starts and finishes a trip', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(minutes: -30));
    await open(tester);
    expect(find.text('New trip for you'), findsOneWidget);
    await tap(tester, find.text('Colombo'));
    expect(find.textContaining('LKR'), findsNothing);
    expect(find.text('2 get on'), findsOneWidget);
    expect(find.text('Start this trip'), findsNothing);
    await tap(tester, find.text('Accept'));

    await tap(tester, find.text('Passengers: 2'));
    expect(find.text('Priya S.'), findsOneWidget);
    expect(find.text('+94775550142'), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();

    backend.startRefused = true;
    await tap(tester, find.text('Start this trip'));
    expect(find.textContaining('still on another trip'), findsOneWidget);
    backend.startRefused = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Start this trip'));
    expect(find.text('On the road'), findsWidgets);

    await tap(tester, find.text('Finish this trip'));
    await tap(tester, find.text('Not yet'));
    expect(backend.trips.single['status'], 'IN_PROGRESS');
    await tap(tester, find.text('Finish this trip'));
    await tap(tester, find.text('Yes, finish the trip'));
    expect(find.text('Trip complete'), findsWidgets);
    expect(find.text('Finish this trip'), findsNothing);
  });

  testScreen('shares the location only during the trip', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(minutes: -30));
    backend.trips.single['acknowledged'] = true;
    gps.granted = false;
    await open(tester, location: '/trips/t1');
    await tap(tester, find.text('Start this trip'));
    expect(find.text('Never on between trips'), findsOneWidget);
    expect(gps.watched, isFalse);
    await tap(tester, find.text('Allow and start the trip'));
    expect(backend.trips.single['status'], 'IN_PROGRESS');
    expect(find.text('Sharing your location'), findsOneWidget);
    expect(gps.watched, isTrue);

    Future<void> drive(double latitude) async {
      gps.sky!.add((latitude: latitude, longitude: 80.1, accuracy: 9));
      await tester.pumpAndSettle();
    }

    await drive(7.0);
    expect(backend.places.single, containsPair('latitude', 7.0));
    expect(tester.widget<RouteMap>(find.byType(RouteMap)).at!.latitude, 7.0);

    // Without a connection the points wait in the phone.
    backend.offline = true;
    await drive(7.1);
    await drive(7.2);
    expect(backend.places, hasLength(1));
    backend.offline = false;
    await tester.pump(const Duration(seconds: 12));
    await drive(7.3);
    expect(backend.places.map((point) => point['latitude']), [7.0, 7.1, 7.2, 7.3]);
    expect(backend.places[1]['ageMs'], greaterThanOrEqualTo(12000));
    expect(backend.places.last['ageMs'], lessThan(1000));

    await tap(tester, find.text('Finish this trip'));
    await tap(tester, find.text('Yes, finish the trip'));
    expect(gps.watched, isFalse);
    expect(find.text('Sharing your location'), findsNothing);
  });

  testScreen('a trip also runs without the location, and goes on after the app was closed', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(minutes: -30));
    backend.trips.single['acknowledged'] = true;
    gps
      ..granted = false
      ..grants = false;
    for (final locale in Texts.supportedLocales) {
      await open(tester, location: '/trips/t1/gps', language: locale.languageCode);
      await checkScreen(tester, locale.languageCode);
    }
    await open(tester, location: '/trips/t1');
    await tap(tester, find.text('Start this trip'));
    await tap(tester, find.text('Start without the location'));
    expect(find.text('Your passengers cannot see the van.'), findsOneWidget);
    await tap(tester, find.text('Turn on the location'));
    expect(gps.watched, isFalse);
    gps.grants = true;
    await tap(tester, find.text('Turn on the location'));
    expect(gps.watched, isTrue);

    await open(tester);
    expect(gps.watched, isTrue);
    // The company finished the trip, and the phone does not know it yet.
    backend.trips.single['status'] = 'COMPLETED';
    gps.sky!.add((latitude: 7.0, longitude: 80.1, accuracy: 9));
    await tester.pumpAndSettle();
    expect(gps.watched, isFalse);
    expect(backend.places, isEmpty);
  });

  testScreen('sees only how many women and men travel before the release', (tester) async {
    backend
      ..released = false
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(days: 1));
    await open(tester, location: '/trips/t1/passengers');
    expect(find.text('Women'), findsOneWidget);
    expect(find.text('Men'), findsOneWidget);
    expect(find.textContaining('You see names, phone numbers and places from'), findsOneWidget);
    expect(find.textContaining('Priya'), findsNothing);

    // On the road the seats and booking numbers are enough to check who is there.
    backend.trips.single['status'] = 'IN_PROGRESS';
    await open(tester, location: '/trips/t1/passengers');
    expect(find.text('BK-TEST1'), findsNWidgets(2));
    await tap(tester, find.text('BK-TEST1').first);
    expect(find.text('1 of 2 on board'), findsOneWidget);
  });

  testScreen('checks tickets at the door and says who did not come', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(minutes: -30));
    backend.trips.single['acknowledged'] = true;
    await open(tester, location: '/trips/t1/passengers');
    expect(find.text('You can check tickets once the trip has started.'), findsOneWidget);
    expect(find.text('Scan ticket'), findsNothing);

    backend.trips.single['status'] = 'IN_PROGRESS';
    await open(tester, location: '/trips/t1/passengers');
    expect(find.text('0 of 2 on board'), findsOneWidget);
    await tap(tester, find.text('Priya S.'));
    expect(find.text('1 of 2 on board'), findsOneWidget);
    await tap(tester, find.text('Priya S.'));
    expect(find.text('0 of 2 on board'), findsOneWidget);

    await tap(tester, find.text('A passenger did not come'));
    await tap(tester, find.text('Did not come'));
    await tap(tester, find.text('Not yet'));
    expect(backend.missed, isFalse);
    await tap(tester, find.text('Did not come'));
    await tap(tester, find.widgetWithText(FilledButton, 'Did not come'));
    expect(backend.missed, isTrue);
    expect(find.text('Did not come'), findsNWidgets(2));

    // The camera reads the same code many times.
    await tap(tester, find.text('Scan ticket'));
    void see(String code) => tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
    see('TK-AAAAAAA2');
    see('TK-AAAAAAA2');
    await tester.pumpAndSettle();
    expect(find.text('Seat A1\nPriya S.'), findsOneWidget);
    expect(find.textContaining('Fare paid online.\nGets off at Jaffna.'), findsOneWidget);
    await tap(tester, find.text('Scan the next ticket'));
    see('TK-AAAAAAA2');
    await tester.pumpAndSettle();
    expect(find.text('Do not board'), findsOneWidget);
    expect(find.textContaining('already used at'), findsOneWidget);
    await tap(tester, find.text('Scan again'));
    see('T1.other');
    await tester.pumpAndSettle();
    expect(find.text('This ticket is for another trip.'), findsOneWidget);
    await tap(tester, find.text('Scan again'));

    await tap(tester, find.text('Type the ticket number instead'));
    await tester.enterText(find.byType(TextField), 'TK-AAAAAAA3');
    await tester.pump();
    await tap(tester, find.text('Check the ticket'));
    expect(find.text('Seat A2\nKamal P.'), findsOneWidget);
    await tap(tester, find.text('Back to the list'));
    expect(find.text('2 of 2 on board'), findsOneWidget);

    backend.paysCash = true;
    for (final locale in Texts.supportedLocales) {
      for (final path in ['passengers', 'scan', 'missed']) {
        backend.boarded.clear();
        await open(tester, location: '/trips/t1/$path', language: locale.languageCode);
        await checkScreen(tester, '$path ${locale.languageCode}');
      }
      await open(tester, location: '/trips/t1/scan', language: locale.languageCode);
      for (final code in ['TK-AAAAAAA2', 'TK-AAAAAAA2', 'nonsense']) {
        see(code);
        await tester.pumpAndSettle();
        await checkScreen(tester, '$code ${locale.languageCode}');
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
      }
    }
  });

  testScreen('takes cash from a passenger once, even when the answer is lost', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(minutes: -30));
    await open(tester, location: '/trips/t1');
    expect(find.text('Cash from passengers'), findsNothing);
    backend.paysCash = true;
    await open(tester, location: '/trips/t1/cash');
    expect(find.text('You can record cash when the trip has started.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Cash from passenger'), findsNothing);

    backend.trips.single['status'] = 'IN_PROGRESS';
    await open(tester, location: '/trips/t1');
    await tap(tester, find.text('Cash from passengers'));
    await tap(tester, find.widgetWithText(FilledButton, 'Cash from passenger'));
    await tester.enterText(find.byType(TextField), '9,001');
    await tester.pumpAndSettle();
    expect(find.textContaining('more than this passenger'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4,000');
    await tester.pumpAndSettle();
    backend.answerLost = true;
    await tap(tester, find.widgetWithText(FilledButton, 'I received LKR 4,000'));
    expect(backend.collected, 4000);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'I received LKR 4,000'));
    expect(backend.cashKeys.toSet(), hasLength(1));
    expect(backend.collected, 4000);
    expect(find.textContaining('Receipt RC-TEST: LKR 4,000'), findsOneWidget);
    expect(find.text('LKR 5,000'), findsWidgets);

    for (final locale in Texts.supportedLocales) {
      for (final path in ['/trips/t1', '/trips/t1/cash', '/trips/t1/cash/BK-TEST1']) {
        await open(tester, location: path, language: locale.languageCode);
        await checkScreen(tester, '$path ${locale.languageCode}');
      }
    }
  });

  testScreen('the driver of a hired van asks for an extra charge', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: Duration.zero);
    backend.trips.single.addAll({'acknowledged': true, 'status': 'IN_PROGRESS'});
    await open(tester, location: '/trips/t1');
    expect(find.text('Extra charge'), findsNothing, reason: 'seats are sold one by one');
    backend.hired = true;
    await open(tester, location: '/trips/t1');
    expect(find.text('Extra charge'), findsNothing, reason: 'the admin has not switched it on');
    backend.extras = true;
    await open(tester, location: '/trips/t1');
    await tap(tester, find.text('Extra charge'));
    await tap(tester, find.text('Extra stop, at most LKR 1,500'));
    final send = find.widgetWithText(FilledButton, 'Send to the passenger');
    await tester.enterText(find.widgetWithText(TextField, 'Amount, LKR'), '1,501');
    await tester.enterText(find.widgetWithText(TextField, 'Short note for the passenger'), 'One more stop');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'more than allowed');
    await tester.enterText(find.widgetWithText(TextField, 'Short note for the passenger'), '');
    await tester.enterText(find.widgetWithText(TextField, 'Amount, LKR'), '1,500');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'the note is missing');
    await tester.enterText(find.widgetWithText(TextField, 'Short note for the passenger'), 'One more stop');
    await tester.pumpAndSettle();
    await tap(tester, send);
    expect((backend.charges.single['type'], backend.charges.single['amount'], backend.charges.single['note']), ('EXTRA_STOP', 1500, 'One more stop'));
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'a second tap sends nothing');
    await tester.scrollUntilVisible(find.text('Waiting for the passenger'), -200, scrollable: find.byType(Scrollable).first);
    expect(find.text('LKR 1,500'), findsOneWidget);
    for (final locale in Texts.supportedLocales) {
      await open(tester, location: '/trips/t1/extra-charge', language: locale.languageCode);
      await checkScreen(tester, locale.languageCode);
    }
  });

  testScreen('a driver reports a problem on the trip and calls for help', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: Duration.zero);
    backend.trips.single.addAll({'acknowledged': true, 'status': 'IN_PROGRESS'});
    await open(tester, location: '/trips/t1');
    await tap(tester, find.text('Get help'));
    await tap(tester, find.text('Van broke down'));
    await tap(tester, find.widgetWithText(FilledButton, 'Send'));
    expect((backend.tickets.single['topic'], backend.tickets.single['tripId']), ('BREAKDOWN', 't1'));
    expect(find.text('HP-TEST1'), findsOneWidget);

    await open(tester, location: '/trips/t1/help/OTHER');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send')).onPressed, isNull);
    await open(tester, location: '/trips/t1/help');
    await tap(tester, find.text('Emergency'));
    await tap(tester, find.widgetWithText(FilledButton, 'Call an ambulance, 1990'));
    expect(backend.called, ['1990']);
    expect((backend.tickets.last['topic'], backend.tickets.last['tripId']), ('EMERGENCY', 't1'));
  });

  testScreen('says from when a trip can start, in every language on a small phone', (tester) async {
    backend
      ..driver.addAll({'joined': true, 'verificationStatus': 'VERIFIED'})
      ..addTrip(startsIn: const Duration(hours: 5));
    backend.trips.single['acknowledged'] = true;
    for (final locale in Texts.supportedLocales) {
      final texts = lookupTexts(locale);
      await open(tester, language: locale.languageCode);
      expect(find.text(texts.goAccepted), findsOneWidget);
      await open(tester, location: '/trips/t1', language: locale.languageCode);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, texts.goStart)).onPressed, isNull);
      await open(tester, location: '/trips/t1/passengers', language: locale.languageCode);
      expect(find.text('Priya S.'), findsOneWidget);
      backend._ticket({'topic': 'LATE', 'tripId': 't1'});
      for (final path in ['/trips/t1/help', '/trips/t1/help/LATE', '/help/h1']) {
        await open(tester, location: path, language: locale.languageCode);
        await checkScreen(tester, '$path ${locale.languageCode}');
      }
    }
  });
}
