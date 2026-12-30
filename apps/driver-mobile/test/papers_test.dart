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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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

  void addTrip({required Duration startsIn}) => trips.add({
    'id': 't1', 'reference': 'TR-TEST1', 'status': 'PUBLISHED', 'company': 'Test Travels', 'seats': 11, 'bookedSeats': 2, 'acknowledged': false,
    'vehicle': {'id': 'v1', 'registrationNumber': 'PE-0000', 'title': 'Toyota Hiace'}, 'from': colombo, 'to': jaffna, 'departsAt': departs,
    'arrivesAt': arrives, 'startsFrom': DateTime.now().toUtc().add(startsIn).toIso8601String(),
    'stops': [
      {'id': 's1', 'place': colombo, 'kind': 'PICKUP', 'at': departs},
      {'id': 's2', 'place': jaffna, 'kind': 'DROPOFF', 'at': arrives},
    ],
  });
  bool ownsCompany = false;
  late final Map<String, Object?> earning = {
    'tripId': 't1', 'from': colombo, 'to': jaffna, 'departsAt': departs, 'arrivesAt': arrives, 'registrationNumber': 'PE-0000', 'bookings': 9,
    'movedHere': 2, 'customers': 36000, 'commission': 3600, 'moved': 8000, 'cash': 0, 'net': 40400, 'state': 'MONEY_ON_THE_WAY',
  };
  static const payout = {
    'id': 'p1', 'payoutOn': '2027-01-08', 'customers': 36000, 'commission': 3600, 'moved': 8000, 'cash': 4500, 'broughtForward': 4100, 'amount': 40000,
    'state': 'PAID', 'bank': 'Test Bank', 'accountEndsWith': '4821', 'reference': 'B-77',
  };
  late final Map<String, Object?> earnings = {
    'nextPayoutOn': '2027-01-15', 'nextAmount': 4320, 'broughtForward': 0, 'smallestPayout': 0, 'bank': 'Test Bank', 'accountEndsWith': '4821',
    'waiting': [{'trip': earning, 'expectedOn': '2027-01-15'}], 'payouts': [payout],
  };
  int uploads = 0;
  bool paysCash = false;
  bool answerLost = false;
  final cashKeys = <String>[];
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
      case ('GET', '/api/v1/driver/trips/t1/passengers'):
        return (200, [
          for (final (seat, name) in [('A1', 'Priya S.'), ('A2', 'Kamal P.')])
            {
              'booking': 'BK-TEST1', 'seat': seat, 'people': 1, 'fullName': name, 'phone': '+94775550142',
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

void main() {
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
          dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = FakeBackend();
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

  testWidgets('tells a driver without a company what to do', (tester) async {
    backend.invited = false;
    await open(tester);
    expect(find.text('No company has added this number yet'), findsOneWidget);
  });

  testWidgets('joins the company, sends the papers and asks for the check', (tester) async {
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

  testWidgets('shows money only to a driver who owns the company', (tester) async {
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
        expect(tester.takeException(), isNull, reason: '$path ${locale.languageCode}');
      }
    }
  });

  testWidgets('shows what must be corrected, in every language on a small phone', (tester) async {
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

  testWidgets('accepts, starts and finishes a trip', (tester) async {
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

  testWidgets('takes cash from a passenger once, even when the answer is lost', (tester) async {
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
        expect(tester.takeException(), isNull, reason: '$path ${locale.languageCode}');
      }
    }
  });

  testWidgets('says from when a trip can start, in every language on a small phone', (tester) async {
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
    }
  });
}
