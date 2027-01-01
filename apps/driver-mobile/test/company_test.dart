import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:driver_mobile/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, OutlinedButton, TextField;
import 'package:mobile_core/mobile_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../packages/mobile-core/test/accessible.dart';

typedef Json = Map<String, Object?>;

const colombo = {'id': 'c', 'nameEn': 'Colombo', 'nameTa': 'கொழும்பு', 'nameSi': 'කොළඹ'};
const jaffna = {'id': 'j', 'nameEn': 'Jaffna', 'nameTa': 'யாழ்ப்பாணம்', 'nameSi': 'යාපනය'};

String later(Duration time) => DateTime.now().toUtc().add(time).toIso8601String();

/// Keeps one owner with one van, like the real backend does.
class FakeBackend implements HttpClientAdapter {
  Json? company;
  Json? me;
  final vans = <Json>[];
  final trips = <Json>[];
  final sent = <(String, Json)>[];
  final submitted = <String>[];
  bool publishRefused = false;
  bool vanBusy = false;
  Json? lead;
  Json? plan;

  void approve() {
    company = {
      'id': 'o1', 'type': 'INDIVIDUAL', 'fullName': 'S. Kumar', 'displayName': 'S. Kumar', 'phone': '+94775550163', 'address': 'Main Street', 'town': 'Jaffna',
      'status': 'VERIFIED', 'carSharingOnly': false, 'documents': <Object?>[], 'missing': <Object?>[],
      'bankAccounts': [{'id': 'b1', 'bankCode': '7010', 'bankName': 'Test Bank', 'branchCode': '001', 'branchName': 'Jaffna', 'holderName': 'S. Kumar', 'lastDigits': '4821', 'status': 'VERIFIED', 'sentAt': later(Duration.zero)}],
    };
    me = driver('VERIFIED');
    vans.add(van()..addAll({'verificationStatus': 'VERIFIED', 'verifiedSeats': 14}));
  }

  Json driver(String status) => {
    'id': 'd1', 'fullName': 'S. Kumar', 'phone': '+94775550163', 'self': true, 'joined': true, 'canDrive': status == 'VERIFIED', 'state': 'AVAILABLE',
    'verificationStatus': status, 'leave': <Object?>[],
  };

  /// The front seat and rows of three.
  List<Json> seatPlan({required Set<String> closed, int seats = 10}) => [
    for (var i = 1; i <= seats; i++)
      {
        'label': '$i', 'row': i == 1 ? 1 : (i - 2) ~/ 3 + 2, 'column': i == 1 ? 1 : [1, 2, 4][(i - 2) % 3], 'kind': closed.contains('$i') ? 'CLOSED' : 'NORMAL',
        'closed': closed.contains('$i'), 'ladies': false,
      },
  ];

  Json tripSeats() {
    final closed = tripClosed;
    return {
      'totalSeats': 10, 'seats': 10 - closed.length, 'notForSale': closed.length, 'booked': 1, 'held': 0, 'free': 9 - closed.length, 'ownSeats': true, 'canChange': true,
      'places': [
        for (final (index, seat) in seatPlan(closed: closed).indexed)
          {...seat, 'seatNo': index + 1, 'state': index == 2 ? 'BOOKED' : closed.contains(seat['label']) ? 'BLOCKED' : 'AVAILABLE'},
      ],
    };
  }

  Set<String> tripClosed = {'10'};

  Json van() => {
    'id': 'v1', 'companyId': 'o1', 'title': 'Toyota Hiace', 'variant': 'High roof', 'variantId': 'hiace', 'categoryId': 'large', 'registrationNumber': 'PE-0000',
    'manufactureYear': 2015, 'declaredSeats': 14, 'airConditioned': true, 'canTravel': false, 'documents': <Object?>[], 'photos': <Object?>[],
    'missingDocuments': ['REGISTRATION', 'INSURANCE', 'REVENUE_LICENCE'], 'drivers': <Object?>[], 'seats': seatPlan(closed: {}), 'seatTemplate': 'STANDARD', 'features': <String, Object?>{},
    'operatingStatus': 'ACTIVE', 'verificationStatus': 'DRAFT', 'renewal': false,
  };

  Json _paper(Json owner, String missing, RequestOptions options) {
    final type = options.queryParameters['type'] as String;
    final paper = {'id': type, 'type': type, 'status': 'PENDING', 'contentType': 'image/jpeg', 'sentAt': later(Duration.zero), 'expiresOn': ?options.queryParameters['expiresOn']};
    owner['documents'] = [...owner['documents']! as List, paper];
    owner[missing] = [...owner[missing]! as List]..remove(type);
    return paper;
  }

  Json trip(Json input, String status) => {
    'id': 't1', 'reference': 'TR-TEST1', 'product': 'RETURN_TRIP', 'from': colombo, 'to': jaffna, 'startsFrom': input['departsAt'], 'commissionPercent': 10,
    'seats': 14, 'totalSeats': 14, 'ownSeats': false, 'closedSeats': <Object?>[], 'seatsBooked': 0, 'seatsHeld': 0, 'vehicle': {'id': 'v1', 'registrationNumber': 'PE-0000', 'title': 'Toyota Hiace'}, ...input, 'stops': <Object?>[], 'status': status,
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
    final path = options.path.replaceFirst('/api/v1', '');
    if (options.method != 'GET') sent.add((path, input));
    if (path.endsWith('/submit')) submitted.add(path);
    switch ((options.method, path)) {
      case (_, '/auth/refresh'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case (_, '/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
      case ('GET', '/driver/profile'):
        return me == null
            ? (404, {'code': 'NOT_A_DRIVER'})
            : (200, {...me!, 'company': 'S. Kumar', 'documents': <Object?>[], 'missing': <Object?>[]});
      case ('GET', '/driver/trips') || ('GET', '/owner/earnings'):
        return (404, {'code': path == '/driver/trips' ? 'NOT_A_DRIVER' : 'NO_COMPANY'});
      case ('GET', '/owner'):
        return company == null ? (404, {'code': 'NO_COMPANY'}) : (200, company);
      case ('POST', '/owner') || ('PUT', '/owner'):
        company = {
          ...?company, 'id': 'o1', ...input, 'displayName': input['businessName'] ?? input['fullName'], 'phone': '+94775550163', 'status': 'DRAFT', 'carSharingOnly': false,
          'documents': <Object?>[], 'missing': ['IDENTITY_FRONT', 'IDENTITY_BACK', 'ADDRESS_PROOF'], 'bankAccounts': <Object?>[],
        };
        return (options.method == 'POST' ? 201 : 200, company);
      case ('POST', '/owner/documents'):
        return (201, _paper(company!, 'missing', options));
      case ('POST', '/owner/submit'):
        company!['status'] = 'PENDING';
        return (200, company);
      case ('GET', '/drivers'):
        return (200, [?me]);
      case ('POST', '/drivers'):
        me = {...driver('DRAFT'), 'self': false, 'joined': false};
        return (201, me);
      case ('GET', '/vehicle-catalogue/variants'):
        return (200, [
          {'id': 'hiace', 'brandId': 'toyota', 'brandName': 'Toyota', 'modelId': 'hiace', 'modelName': 'Hiace', 'name': 'High roof', 'suggestedCategoryId': 'large', 'codeVerified': true, 'active': true, 'capacityStatus': 'UNKNOWN'},
        ]);
      case ('GET', '/vehicles/seat-templates'):
        return (200, [
          {'template': 'STANDARD', 'seats': seatPlan(closed: {})},
          {'template': 'BUS', 'seats': seatPlan(closed: {'8', '9', '10'})},
        ]);
      case ('GET', '/trips/t1/seats'):
        return (200, tripSeats());
      case ('PUT', '/trips/t1/seats'):
        tripClosed = {...(input['closedSeats']! as List).cast<String>()};
        return (200, tripSeats());
      case ('GET', '/vehicles'):
        return (200, vans);
      case ('POST', '/vehicles'):
        vans.add(van()..addAll({'declaredSeats': input['passengerSeats'], 'seatTemplate': input['seatTemplate'], 'airConditioned': input['airConditioned']}));
        return (201, vans.single);
      case ('POST', '/vehicles/v1/driver-assignments/primary'):
        vans.single['drivers'] = [
          {'id': 'a1', 'driverId': input['driverId'], 'name': 'S. Kumar', 'role': 'PRIMARY', 'from': later(Duration.zero), 'current': true, 'canDrive': false},
        ];
        return (200, vans.single);
      case ('POST', '/vehicles/v1/submit'):
        vans.single['verificationStatus'] = 'PENDING';
        return (200, vans.single);
      case ('GET', '/owner/banks'):
        return (200, [{'code': '7010', 'name': 'Test Bank'}]);
      case ('GET', '/places'):
        return (200, [
          for (final place in [colombo, jaffna]) {...place, 'type': 'TOWN', 'areaEn': 'Area', 'latitude': 7, 'longitude': 80},
        ]);
      case ('GET', _) when path.startsWith('/routes'):
        return (200, {'distanceKm': 395, 'minutes': 480, 'estimated': false});
      case ('GET', '/trips/vans'):
        return (200, [
          {
            'id': 'v1', 'registrationNumber': 'PE-0000', 'title': 'Toyota Hiace', 'seats': 10, 'wholeOnly': false, 'layout': seatPlan(closed: {}), 'commissionPercent': 10, if (vanBusy) 'problem': 'BUSY',
            'drivers': [
              {'id': 'd1', 'fullName': 'S. Kumar', 'role': 'PRIMARY'},
              {'id': 'd2', 'fullName': 'R. Nathan', 'problem': 'AWAY'},
            ],
          },
        ]);
      case ('GET', '/trips'):
        return (200, trips);
      case ('POST', '/trips') || ('PUT', '/trips/t1'):
        trips
          ..clear()
          ..add(trip(input, 'DRAFT'));
        return (options.method == 'POST' ? 201 : 200, trips.single);
      case ('POST', '/trips/t1/publish'):
        if (publishRefused) return (409, {'code': 'DRIVER_BUSY'});
        trips.single['status'] = 'PUBLISHED';
        return (200, trips.single);
      case ('GET', '/private-hires/leads'):
        return (200, [?lead]);
      case ('GET', '/private-hires/leads/r1/vans'):
        return (200, [
          {
            'id': 'v1', 'registrationNumber': 'PE-0000', 'title': 'Toyota Hiace', 'seats': 14, 'airConditioned': true, 'commissionPercent': 10,
            'drivers': [{'id': 'd1', 'fullName': 'S. Kumar'}],
            'givesWay': [{'departsAt': later(const Duration(days: 9)), 'from': jaffna, 'to': colombo}],
          },
        ]);
      case ('POST', '/private-hires/quotes'):
        lead!['quotes'] = [{...input, 'id': 'q1', 'company': 'S. Kumar', 'vehicle': 'Toyota Hiace', 'seats': 14, 'airConditioned': true, 'status': 'OFFERED'}];
        return (201, lead);
      case ('POST', '/private-hires/quotes/q1/withdraw'):
        ((lead!['quotes']! as List).single as Json)['status'] = 'WITHDRAWN';
        return (200, lead);
      case ('POST', '/private-hires/leads/r1/dismiss'):
        lead = null;
        return (204, null);
      case ('GET', '/trips/t1/transfers'):
        return (200, plan);
      case ('POST', '/trips/t1/transfers'):
        plan = {
          ...plan!, 'problem': 'NOT_ON_SALE', 'bookings': <Object?>[], 'targets': <Object?>[],
          'moved': [
            {
              'reference': 'BK-TEST1', 'passenger': 'Priya S.', 'people': 2, 'company': 'Jana Travels', 'fromSeats': 'A1, A2', 'seats': 'C1, C2', 'answer': 'WAITING',
              'answerBy': later(const Duration(days: 3)), 'departsAt': later(const Duration(days: 4)), 'movedAt': later(Duration.zero),
            },
          ],
        };
        trips.clear();
        return (200, plan);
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
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async =>
      XFile.fromData(utf8.encode('picture-bytes'));
}

void main() {
  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    ImagePickerPlatform.instance = FakeCamera();
  });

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

  Future<void> tap(WidgetTester tester, Finder what) async {
    if (what.evaluate().isEmpty) await tester.scrollUntilVisible(what, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  void addTrip() => backend.trips.add({
    ...backend.trip({'departsAt': later(const Duration(days: 4)), 'arrivesAt': later(const Duration(days: 4, hours: 8)), 'mode': 'FLEXIBLE', 'seatPrice': 4800, 'acceptsTransfers': true}, 'PUBLISHED'),
    'seatsBooked': 2,
    'lockedMode': 'SEAT_ONLY',
  });

  void addPlan() => backend.plan = {
    'tripId': 't1', 'company': 'S. Kumar', 'vehicle': 'PE-0000', 'from': colombo, 'to': jaffna, 'departsAt': later(const Duration(days: 4)),
    'until': later(const Duration(days: 3, hours: 21)), 'seats': 14, 'passengers': 2, 'earnsIfRuns': 8640, 'moved': <Object?>[],
    'terms': {'mayRefuse': true, 'mayChooseOther': true, 'refundPercent': 100, 'withoutAnswer': 'ACCEPT', 'answerUntilHours': 1},
    'bookings': [{'reference': 'BK-TEST1', 'passenger': 'Priya S.', 'people': 2, 'seats': 'A1, A2'}],
    'targets': [
      for (final (id, company, free, possible) in [('t2', 'Jana Travels', 2, true), ('t3', 'Small Vans', 1, false)])
        {
          'tripId': id, 'company': company, 'vehicle': 'PF-0000', 'departsAt': later(const Duration(days: 4)), 'arrivesAt': later(const Duration(days: 4, hours: 8)),
          'seats': 11, 'freeSeats': free, 'possible': possible, 'newSeats': [if (possible) 'C1, C2'], 'firstCompanyGets': 0,
        },
    ],
  };

  void addLead() => backend.lead = {
    'id': 'r1', 'from': colombo, 'to': jaffna, 'departsAt': later(const Duration(days: 10)), 'arrivesAt': later(const Duration(days: 10, hours: 8)),
    'answersUntil': later(const Duration(hours: 5)), 'pricesUntil': later(const Duration(hours: 20)), 'passengers': 10, 'largeBags': 4, 'airConditioned': true, 'distanceKm': 395,
    'note': 'One breakfast stop', 'status': 'OPEN', 'quotes': <Object?>[],
  };

  testScreen('registers the owner, the van and the way to the bank account', (tester) async {
    await open(tester);
    expect(find.text('Sell a trip'), findsNothing);
    await tap(tester, find.widgetWithText(FilledButton, 'Register your company or van'));

    await tap(tester, find.text('Save'));
    expect(find.text('Please fill this in.'), findsNWidgets(3));
    expect(backend.company, isNull);
    await enter(tester, 'Full name as on the identity card', 'S. Kumar');
    await enter(tester, 'Identity card number', '000000000v');
    await enter(tester, 'Address', 'Main Street');
    await enter(tester, 'Town', 'Jaffna');
    await tap(tester, find.text('Save'));
    expect(backend.company, containsPair('identityNumber', '000000000V'));
    expect(backend.me, containsPair('phone', '+94775550163'));

    for (final paper in ['Identity card, front', 'Identity card, back', 'Proof of address, not older than 3 months']) {
      await tap(tester, find.bySemanticsLabel('Upload: $paper'));
      await tap(tester, find.text('Choose a photo'));
    }
    await tap(tester, find.text('Send for checking'));
    expect(backend.submitted, ['/owner/submit']);

    await tap(tester, find.text('Next: your van'));
    await tap(tester, find.text('Model'));
    await tap(tester, find.text('Toyota Hiace').last);
    await enter(tester, 'Year', '2015');
    await enter(tester, 'Registration number', 'PE-0000');
    // Exactly what the owner reads on the registration, without the driver.
    await enter(tester, 'Passenger seats on the registration', '10');
    expect(find.text('10 available, 0 unavailable'), findsOneWidget);
    await tap(tester, find.text('Bus-style van'));
    expect(find.text('7 available, 3 unavailable'), findsOneWidget);
    expect(find.bySemanticsLabel('Seat 1, Free'), findsOneWidget);
    expect(find.bySemanticsLabel('Seat 8, Unavailable'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect(backend.vans.single, allOf(containsPair('declaredSeats', 10), containsPair('seatTemplate', 'BUS')));

    // Three papers and six photos. The two papers that not every van needs are not missing.
    expect(find.text('Needed'), findsNWidgets(9));
    expect(find.text('No driver yet'), findsOneWidget);
    await tap(tester, find.text('I drive this van'));
    expect(find.text('S. Kumar (you) drives this van'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Send for checking')).onPressed, isNull);

    backend.vans.single.addAll({'missingDocuments': <Object?>[], 'photos': [for (final view in SaveVehiclePhotoView.values) view.value]});
    await open(tester, location: '/company/vans/v1');
    await tap(tester, find.text('Send for checking'));
    expect(backend.submitted, ['/owner/submit', '/vehicles/v1/submit']);
    await tap(tester, find.text('Next: your bank account'));
    expect(find.text('Where we send your earnings'), findsOneWidget);
    await tap(tester, find.text('See my registration'));
    expect(find.text('Being checked'), findsNWidgets(2));
  });

  testScreen('sells a trip once, also when it could not go on sale the first time', (tester) async {
    backend.approve();
    await open(tester);
    await tap(tester, find.text('Sell a trip'));
    await tap(tester, find.text('Put it on sale'));
    expect(backend.trips, isEmpty);

    for (final (row, place) in [('From', 'Colombo'), ('To', 'Jaffna')]) {
      await tap(tester, find.text(row));
      await tap(tester, find.text(place).last);
    }
    await tap(tester, find.text('Date'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Leaves at'));
    await tap(tester, find.text('OK'));
    expect(find.textContaining('395 km by road'), findsOneWidget);
    await enter(tester, 'Price for a seat, LKR', '4,800');
    await enter(tester, 'Price for the full van, LKR', '65000');
    await tap(tester, find.textContaining('PE-0000, Toyota Hiace'));
    expect(find.text('LKR 480'), findsOneWidget);
    expect(find.text('LKR 4,320'), findsOneWidget);
    expect(find.text('LKR 58,500'), findsOneWidget);

    // Seats for this trip only.
    expect(find.text('10 available, 0 unavailable'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Seat 1, Free'));
    await tap(tester, find.bySemanticsLabel('Seat 10, Free'));
    await tap(tester, find.bySemanticsLabel('Seat 1, Unavailable'));
    expect(find.text('9 available, 1 unavailable'), findsOneWidget);

    backend.publishRefused = true;
    await tap(tester, find.text('Put it on sale'));
    expect(find.textContaining('This driver has another trip at that time.'), findsOneWidget);
    backend.publishRefused = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Put it on sale'));
    expect(find.text('The trip is on sale.'), findsOneWidget);
    expect([for (final (path, _) in backend.sent) if (path.startsWith('/trips')) path], ['/trips', '/trips/t1/publish', '/trips/t1', '/trips/t1/publish']);
    final trip = backend.trips.single;
    expect(trip['closedSeats'], ['10']);
    expect(trip, allOf(containsPair('seatPrice', 4800), containsPair('wholeVehiclePrice', 65000), containsPair('mode', 'FLEXIBLE'), containsPair('status', 'PUBLISHED')));
    // 8 AM in Sri Lanka, and eight hours on the road.
    expect(trip['departsAt'], contains('T02:30:00'));
    expect(trip['arrivesAt'], contains('T10:30:00'));
  });

  testScreen('opens and closes seats of a trip, but not one with a passenger', (tester) async {
    backend.approve();
    await open(tester, location: '/company/trips/t1/seats');
    expect(find.bySemanticsLabel('Seat 3, Booked'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Seat 3, Booked'));
    await tap(tester, find.bySemanticsLabel('Seat 10, Unavailable'));
    await tap(tester, find.bySemanticsLabel('Seat 9, Free'));
    await tap(tester, find.bySemanticsLabel('Seat 8, Free'));
    await tap(tester, find.text('Save the seats'));
    expect(backend.sent.last.$2, {'closedSeats': ['8', '9']});
    expect(find.bySemanticsLabel('Seat 8, Unavailable'), findsOneWidget);
    expect(find.bySemanticsLabel('Seat 10, Free'), findsOneWidget);
  });

  testScreen('answers a request for a full van and takes the price back', (tester) async {
    backend
      ..approve()
      ..vanBusy = true;
    addLead();
    await open(tester);
    await tap(tester, find.text('New full van request'));
    expect(find.text('One breakfast stop'), findsOneWidget);
    await tap(tester, find.text('Send price'));
    expect(find.text('Enter an amount, for example 4500.'), findsOneWidget);
    await enter(tester, 'Price for the trip, LKR', '52000');
    await enter(tester, 'Waiting included, hours', '13');
    await tap(tester, find.text('Send price'));
    expect(find.text('Enter a number from 0 to 12.'), findsOneWidget);
    await enter(tester, 'Waiting included, hours', '1');
    expect(find.text('LKR 46,800'), findsOneWidget);
    expect(find.textContaining('This van also sells seats'), findsOneWidget);
    await tap(tester, find.text('Send price'));
    expect(backend.sent.last.$2, allOf(containsPair('price', 52000), containsPair('waitingHoursIncluded', 1), containsPair('driverId', 'd1')));
    expect(find.text('Price sent'), findsOneWidget);
    await tap(tester, find.text('Take the price back'));
    expect(find.text('Not taken'), findsOneWidget);
  });

  testScreen('moves passengers only after asking again', (tester) async {
    backend.approve();
    addTrip();
    addPlan();
    await open(tester);
    await tap(tester, find.text('Only 2 of 14 seats sold'));
    expect(find.text('LKR 8,640'), findsOneWidget);
    expect(find.text('Run the trip as planned'), findsOneWidget);
    expect(find.textContaining('Small Vans cannot be chosen'), findsOneWidget);
    await tap(tester, find.text('Move passengers: 2'));
    await tap(tester, find.text('Not yet'));
    expect(backend.plan!['moved'], isEmpty);
    await tap(tester, find.text('Move passengers: 2'));
    await tap(tester, find.text('Yes'));
    expect(backend.sent.last.$2, {'toTripId': 't2'});
    expect(find.text('Jana Travels, seat C1, C2'), findsOneWidget);
    await tap(tester, find.text('Back'));
    expect(find.text('Only 2 of 14 seats sold'), findsNothing);
  });

  testScreen('every screen fits a small phone in every language', (tester) async {
    backend.approve();
    addTrip();
    addPlan();
    addLead();
    for (final locale in Texts.supportedLocales) {
      for (final path in [
        '/', '/company', '/company/about', '/company/new-van', '/company/vans/v1', '/company/bank', '/company/sell', '/company/trips/t1/seats', '/company/requests', '/company/requests/r1',
        '/company/requests/gone', '/company/trips/t1/move',
      ]) {
        await open(tester, location: path, language: locale.languageCode);
        await checkScreen(tester, '$path ${locale.languageCode}');
      }
    }
  });
}
