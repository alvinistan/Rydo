import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart' show CheckboxListTile, TextField;
import 'package:mobile_core/mobile_core.dart';
import 'package:passenger_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../packages/mobile-core/test/accessible.dart';

typedef Json = Map<String, Object?>;

/// Keeps one car owner, like the real backend does.
class FakeBackend implements HttpClientAdapter {
  Json? company;
  Json? driver;
  Json? car;
  bool carRefused = false;
  final Json sharing = {'status': 'DRAFT', 'cars': <Object?>[]};
  final List<Json> requests = [];
  final submitted = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    await body?.drain<void>();
    final (status, answer) = _answer(options);
    return ResponseBody.fromString(jsonEncode(answer), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  Json _paper(Json owner, String list, String missing, RequestOptions options) {
    final type = options.queryParameters['type'] as String;
    final paper = {
      'id': type, 'type': type, 'status': 'PENDING', 'contentType': 'image/jpeg', 'sentAt': '2026-12-30T10:00:00Z',
      'expiresOn': ?options.queryParameters['expiresOn'],
    };
    (owner[list]! as List).add(paper);
    owner[missing] = [...owner[missing]! as List]..remove(type);
    return paper;
  }

  (int, Object?) _answer(RequestOptions options) {
    final input = options.data is String ? jsonDecode(options.data as String) as Json : const <String, Object?>{};
    final path = options.path.replaceFirst('/api/v1', '');
    if (path.endsWith('/submit')) submitted.add(path);
    switch ((options.method, path)) {
      case (_, '/auth/refresh'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case (_, '/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
      case ('GET', '/owner'):
        return company == null ? (404, {'code': 'NO_COMPANY'}) : (200, company);
      case ('POST', '/owner'):
        expect(input['carSharingOnly'], isTrue);
        company = {
          'id': 'o1', 'type': 'INDIVIDUAL', 'fullName': input['fullName'], 'displayName': input['fullName'], 'phone': '+94771234567',
          'status': 'DRAFT', 'carSharingOnly': true, 'documents': <Object?>[], 'bankAccounts': <Object?>[],
          'missing': ['IDENTITY_FRONT', 'IDENTITY_BACK'],
        };
        return (201, company);
      case ('POST', '/owner/documents'):
        return (201, _paper(company!, 'documents', 'missing', options));
      case ('GET', '/owner/banks'):
        return (200, [{'code': '7010', 'name': 'Bank of Ceylon'}]);
      case ('POST', '/owner/bank-accounts'):
        (company!['bankAccounts']! as List).add({
          'id': 'b1', 'bankCode': input['bankCode'], 'bankName': 'Bank of Ceylon', 'branchCode': input['branchCode'],
          'branchName': input['branchName'], 'holderName': input['holderName'], 'lastDigits': '6789', 'status': 'PENDING',
          'sentAt': '2026-12-30T10:00:00Z',
        });
        return (201, company);
      case ('POST', '/owner/submit'):
        return (200, company!..['status'] = 'PENDING');
      case ('GET', '/driver/profile'):
        return driver == null ? (404, {'code': 'NOT_A_DRIVER'}) : (200, driver);
      case ('POST', '/drivers'):
        driver = {
          'id': 'd1', 'company': company!['displayName'], 'joined': true, 'fullName': input['fullName'], 'phone': input['phone'],
          'verificationStatus': 'DRAFT', 'state': 'AVAILABLE', 'leave': <Object?>[], 'documents': <Object?>[],
          'missing': ['LICENCE_NUMBER', 'LICENCE_FRONT', 'LICENCE_BACK', 'PHOTO'],
        };
        return (201, {
          'id': 'd1', 'fullName': input['fullName'], 'phone': input['phone'], 'state': 'AVAILABLE', 'verificationStatus': 'DRAFT',
          'self': true, 'joined': true, 'leave': <Object?>[], 'missing': <Object?>[], 'documents': <Object?>[], 'canDrive': false,
        });
      case ('PUT', '/driver/profile'):
        driver!.addAll(input);
        driver!['missing'] = [...driver!['missing']! as List]..remove('LICENCE_NUMBER');
        return (200, driver);
      case ('POST', '/driver/documents'):
        return (201, _paper(driver!, 'documents', 'missing', options));
      case ('POST', '/driver/submit'):
        return (200, driver!..['verificationStatus'] = 'PENDING');
      case ('GET', '/car-sharing/status'):
        return (200, {'open': false});
      case ('GET', '/car-sharing/owner'):
        return (200, sharing);
      case ('PUT', '/car-sharing/emergency-contact'):
        return (200, sharing..['emergencyPhone'] = input['phone']);
      case ('POST', '/car-sharing/owner/submit'):
        return (200, sharing..['status'] = 'PENDING');
      case ('GET', '/car-sharing/model-requests'):
        return (200, requests);
      case ('POST', '/car-sharing/model-requests'):
        requests.add({'id': 'r1', 'model': input['model'], 'status': 'OPEN', 'sentAt': '2026-12-30T10:00:00Z'});
        return (201, requests);
      case ('GET', '/vehicle-catalogue/variants'):
        return (200, [
          {
            'id': 'v1', 'modelId': 'm1', 'brandName': 'Toyota', 'modelName': 'Prius', 'name': '', 'modelCode': 'ZVW30',
            'capacityStatus': 'REFERENCE_ONLY', 'codeVerified': true, 'active': true,
          },
        ]);
      case ('GET', '/vehicle-catalogue/features'):
        return (200, [
          for (final code in ['AIRBAGS', 'CURTAINS'])
            {'id': 'f-$code', 'code': code, 'name': code, 'group': 'CLIMATE', 'valueType': 'BOOLEAN', 'active': true},
        ]);
      case ('GET', '/vehicles'):
        return (200, [?car]);
      case ('POST', '/vehicles'):
        car = {
          'id': 'c1', 'companyId': 'o1', 'categoryId': 'k1', 'title': 'Toyota Prius', 'variant': '', 'canTravel': false, 'renewal': false,
          'declaredSeats': input['passengerSeats'], 'documents': <Object?>[], 'drivers': <Object?>[], 'seats': <Object?>[], 'photos': <Object?>[],
          'missingDocuments': ['REGISTRATION', 'INSURANCE', 'REVENUE_LICENCE'], 'operatingStatus': 'ACTIVE', 'verificationStatus': 'DRAFT', 'seatTemplate': 'CUSTOM', ...input,
        };
        return (201, car);
      case ('PUT', '/vehicles/c1'):
        return (200, car!..addAll(input));
      case ('POST', '/vehicles/c1/documents'):
        return (201, _paper(car!, 'documents', 'missingDocuments', options));
      case ('POST', '/vehicles/c1/submit'):
        return (200, car!..['verificationStatus'] = 'PENDING');
      case ('POST', '/car-sharing/cars/c1/submit'):
        if (carRefused) {
          carRefused = false;
          return (500, {'code': 'INTERNAL_ERROR'});
        }
        (sharing['cars']! as List).add({'vehicleId': 'c1', 'status': 'PENDING'});
        return (200, sharing);
    }
    if (path.startsWith('/vehicles/c1/images/')) {
      (car!['photos']! as List).add(path.split('/').last);
      return (200, car);
    }
    if (path.startsWith('/actuator')) return (200, {'status': 'UP'});
    fail('unexpected ${options.method} $path');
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
    ImagePickerPlatform.instance = FakeCamera();
  });

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String text) =>
      tester.enterText(find.ancestor(of: find.text(label), matching: find.byType(TextField)), text);

  Future<void> choose(WidgetTester tester, String label, String option) async {
    await tap(tester, find.text(label));
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  Future<void> upload(WidgetTester tester, String name, {bool ends = false}) async {
    await tap(tester, find.bySemanticsLabel('Upload: $name'));
    if (ends) {
      await tap(tester, find.text('${DateTime.now().day}'));
      await tap(tester, find.text('OK'));
    }
    await tap(tester, find.text('Choose a photo'));
  }

  testScreen('a person registers with a car and sends everything for the check', (tester) async {
    await open(tester);
    await tap(tester, find.text('Car Sharing'));
    await tap(tester, find.text('Share your car'));
    await tap(tester, find.text('Register as a car owner'));

    await tap(tester, find.text('Save'));
    expect(find.text('Enter 12 digits, or 9 digits and V or X.'), findsOneWidget);
    await type(tester, 'Full name as on the identity card', 'R. Nathan');
    await type(tester, 'Identity card number', '901234567v');
    await type(tester, 'Emergency contact', '077 765 4321');
    await tap(tester, find.text('Save'));
    expect(backend.sharing['emergencyPhone'], '+94777654321');
    expect(backend.driver?['phone'], '+94771234567');
    await upload(tester, 'Identity card, front');
    await upload(tester, 'Identity card, back');
    await tap(tester, find.text('Next: licence and bank'));

    await type(tester, 'Driving licence number', 'b 0000-000');
    await tap(tester, find.bySemanticsLabel('Save: Driving licence number'));
    expect(backend.driver?['licenceNumber'], 'B0000000');
    await upload(tester, 'Driving licence, front', ends: true);
    await upload(tester, 'Driving licence, back');
    await upload(tester, 'Your photo');
    await upload(tester, 'Bank book or statement');
    await choose(tester, 'Bank', 'Bank of Ceylon');
    await type(tester, 'Branch', 'Jaffna');
    await type(tester, 'Branch code, 3 digits', '042');
    await type(tester, 'Account number', '0012 3456 789');
    await type(tester, 'Name on the account', 'R. Nathan');
    await tap(tester, find.bySemanticsLabel('Send for checking: Bank account'));
    expect(find.text('Bank of Ceylon, ending 6789'), findsOneWidget);
    await tap(tester, find.text('Next: your car'));

    await type(tester, 'Brand, model and year', 'Toyota Aqua, 2015');
    await tap(tester, find.text('Ask us to add it'));
    expect(find.text('We are checking this. The answer appears here.'), findsOneWidget);
    await choose(tester, 'Model', 'Toyota Prius');
    await type(tester, 'Year', '2016');
    await type(tester, 'Registration number', 'CAB-1234');
    await type(tester, 'Seats, with the driver', '5');
    await tap(tester, find.text('Save'));
    expect(backend.car?['passengerSeats'], 4);
    await upload(tester, 'Registration');
    await upload(tester, 'Insurance', ends: true);
    await upload(tester, 'Revenue licence', ends: true);
    for (final view in ['Front', 'Back', 'Left side', 'Right side', 'Inside, front', 'Inside, seats']) {
      await upload(tester, view);
    }
    await tap(tester, find.text('Next: features'));

    expect(find.byType(CheckboxListTile), findsNWidgets(2), reason: 'only what fits cars');
    await tap(tester, find.text('AIRBAGS'));
    await choose(tester, 'Gears', 'Automatic');
    await type(tester, 'Large bags that fit', '2');
    // The last step fails once. The next try sends only what is left.
    backend.carRefused = true;
    await tap(tester, find.text('Send for checking'));
    expect(backend.car, allOf(containsPair('features', {'f-AIRBAGS': 'true'}), containsPair('transmission', 'AUTOMATIC'), containsPair('luggagePieces', 2)));
    await tester.pump(const Duration(seconds: 5));
    await tap(tester, find.text('Send for checking'));
    expect(backend.submitted, [
      '/owner/submit', '/driver/submit', '/car-sharing/owner/submit', '/vehicles/c1/submit', '/car-sharing/cars/c1/submit', '/car-sharing/cars/c1/submit',
    ]);

    expect(find.text('We are checking your registration. We show the result here.'), findsOneWidget);
    expect(find.text('Being checked'), findsNWidgets(5));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Share your car'), findsOneWidget);
  });

  testScreen('every step fits a small phone in every language', (tester) async {
    backend._answer(RequestOptions(method: 'POST', path: '/api/v1/owner', data: '{"fullName": "R. Nathan", "carSharingOnly": true}'));
    backend._answer(RequestOptions(method: 'POST', path: '/api/v1/drivers', data: '{"fullName": "R. Nathan", "phone": "+94771234567"}'));
    backend._answer(
      RequestOptions(
        method: 'POST',
        path: '/api/v1/vehicles',
        data: '{"variantId": "v1", "registrationNumber": "CAB-1234", "manufactureYear": 2016, "passengerSeats": 4, "airConditioned": true, "features": {}}',
      ),
    );
    backend.company!.addAll({'status': 'MORE_INFO', 'message': 'The card is dark.'});
    for (final locale in Texts.supportedLocales) {
      backend.sharing.remove('emergencyPhone');
      await open(tester, location: '/share', language: locale.languageCode);
      final texts = lookupTexts(locale);
      expect(find.text(texts.shareRegister), findsOneWidget);
      backend.sharing['emergencyPhone'] = '+94777654321';
      for (final (location, text) in [
        ('/share', texts.shareMyCars), ('/share/about', texts.shareIdentity), ('/share/licence', texts.ownBankTitle),
        ('/share/cars/new', texts.shareNoModel), ('/share/cars/c1', texts.ownPhotos), ('/share/cars/c1/features', texts.ownAc),
      ]) {
        await open(tester, location: location, language: locale.languageCode);
        expect(find.text(text), findsOneWidget, reason: '$locale $location');
      }
    }
    await open(tester, location: '/share/cars/unknown');
    expect(find.text('Page not found'), findsOneWidget);
  });
}
