import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' hide Notification;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Checkbox, FilledButton, TextField;
import 'package:mobile_core/mobile_core.dart';
import 'package:passenger_mobile/alerts.dart';
import 'package:passenger_mobile/main.dart';
import 'package:passenger_mobile/seats/search.dart';
import 'package:passenger_mobile/seats/track_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../packages/mobile-core/test/accessible.dart';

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
  bool seatsSold = true;

  Json? review;
  bool finished = false;

  Json now = {'state': 'WAITING'};
  bool shared = false;
  int looked = 0;

  Json? request;
  Json? charge;
  bool cashPossible = false;
  String? paidDriver;
  String? acceptedBy;

  void answer() => request!['quotes'] = [
    {
      'id': 'q1', 'status': 'OFFERED', 'company': 'Jana Travels', 'vehicle': 'Toyota Hiace', 'seats': 9, 'airConditioned': true, 'price': 52000,
      'fuelIncluded': true, 'tollsIncluded': true, 'parkingIncluded': false, 'waitingHoursIncluded': 1, 'extraHourPrice': 1200,
    },
  ];

  void hired() {
    booking = _wholeVan(8, 52000)..addAll({'status': 'CONFIRMED', 'registrationNumber': 'PY-1234', 'driver': 'S. Kumar'});
    charge = {
      'id': 'c1', 'bookingId': 'b1', 'type': 'EXTRA_STOP', 'note': 'One more stop, at Anuradhapura', 'amount': 1500, 'status': 'PENDING_APPROVAL',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  final List<Json> tickets = [];
  bool helpDown = false;

  Json ticket(String topic, {String side = 'PASSENGER', String? booking, String? trip, String? text, String status = 'OPEN'}) {
    final ticket = <String, Object?>{
      'id': 'h${tickets.length + 1}', 'reference': 'HP-TEST${tickets.length + 1}', 'side': side, 'topic': topic, 'status': status, 'bookingId': ?booking,
      'tripId': ?trip, 'createdAt': DateTime.now().toUtc().toIso8601String(),
      'messages': [if (text != null) {'staff': false, 'text': text, 'at': DateTime.now().toUtc().toIso8601String()}],
    };
    tickets.add(ticket);
    return ticket;
  }

  final List<Json> refunds = [];
  final List<Json> alerts = [];
  String? alertsLanguage;
  String? readUntil;

  Json alert(String code, {String audience = 'PASSENGER', String? link, String? linkId, bool read = false, Duration ago = Duration.zero}) => {
    'id': '$code-$audience', 'audience': audience, 'code': code, 'title': 'About $code', 'text': 'Text of $code', 'link': ?link, 'linkId': ?linkId, 'read': read,
    'createdAt': DateTime.now().subtract(ago).toUtc().toIso8601String(),
  };

  /// The booking is paid to the driver, who has taken some of it.
  Json payCash({int received = 0}) {
    final fare = booking!['fare']! as int;
    booking!.addAll({'paymentMethod': 'CASH', 'cashPossible': false});
    return {
      'due': fare, 'collected': received, 'outstanding': fare - received,
      'receipts': [if (received > 0) {'reference': 'RC-TEST', 'amount': received, 'at': leaves.toIso8601String()}],
    };
  }

  void giveBack(num amount, String reason) {
    final now = DateTime.now().toUtc().toIso8601String();
    refunds.add({
      'id': 'f1', 'amount': amount, 'paid': booking!['fare'], 'reason': reason, 'status': 'SENT', 'extraCharge': false, 'createdAt': now, 'sentAt': now, 'test': true,
    });
  }

  /// A paid booking of two seats that was moved from Nila Travels.
  void moved({int refund = 9600}) => booking = {
    ..._wholeVan(2, 9600), 'reference': 'BK-TEST', 'product': 'RETURN_TRIP', 'type': 'SEAT', 'status': 'CONFIRMED', 'company': 'Jana Travels',
    'registrationNumber': 'JT-0001', 'driver': 'V. Suresh', 'seatPrice': 4800,
    'passengers': [
      for (final seat in [3, 4]) {'seatNo': seat, 'seat': '$seat', 'fullName': 'Priya Test', 'phone': '+94771234567'},
    ],
    'move': {
      'fromCompany': 'Nila Travels', 'fromDepartsAt': leaves.subtract(const Duration(minutes: 30)).toIso8601String(), 'fromSeats': ['1', '2'],
      'movedAt': DateTime.now().toUtc().toIso8601String(), 'answer': 'WAITING', 'answerBy': leaves.subtract(const Duration(hours: 1)).toIso8601String(),
      'mayRefuse': true, 'mayChooseOther': true, 'refund': refund, 'withoutAnswer': 'ACCEPT',
    },
  };

  /// A paid booking of two seats that can be moved or held.
  void paid({bool open = true}) {
    moved();
    final until = (open ? leaves : DateTime.now().toUtc()).subtract(const Duration(hours: 3)).toIso8601String();
    booking!
      ..remove('move')
      ..['options'] = {'move': open, 'moveUntil': until, 'hold': open, 'holdUntil': until, 'tokenMonths': 6}
      ..['cancellation'] = {'refund': 6720, 'fee': 2880, 'percent': 70, 'until': leaves.toIso8601String()};
  }

  final List<Json> holds = [];
  String? tripsOn;

  Json hold() {
    final ticket = <String, Object?>{
      'token': 'RH-TEST-2345', 'status': 'HELD', 'value': 9600, 'validUntil': '2027-07-01T18:29:59Z', 'heldAt': DateTime.now().toUtc().toIso8601String(), 'seats': 2,
      'from': colombo, 'to': jaffna, 'firstDeparture': leaves.toIso8601String(), 'booking': {'id': 'b1', 'reference': 'BK-TEST'},
    };
    holds.add(ticket);
    return ticket;
  }

  Json get _changeTrips => {
    'value': 9600, 'seats': 2,
    'trips': [
      for (final (id, price) in [('t8', 4000), ('t9', 5500)])
        {
          'tripId': id, 'company': 'Sitha Cabs', 'vehicle': 'Toyota Hiace $id', 'departsAt': _on['at'], 'arrivesAt': _off['at'], 'freeSeats': 7, 'seatPrice': price,
          'price': price * 2, 'toPay': price == 5500 ? 1400 : 0, 'back': price == 4000 ? 1600 : 0,
        },
    ],
  };

  /// The booking on the new trip. A dearer one waits for the rest of the money.
  Json _changed(Json input) {
    accepted = input;
    final dear = input['tripId'] == 't9';
    return booking = {
      ...booking!, 'reference': 'BK-NEW', 'replaces': {'id': 'b0', 'reference': 'BK-TEST'}, 'fare': input['price'],
      if (dear) ...{
        'status': 'PENDING_PAYMENT', 'heldUntil': DateTime.now().add(const Duration(minutes: 8)).toUtc().toIso8601String(), 'due': 1400, 'credit': 9600,
      },
    };
  }

  Json _answered(String answer) => booking!..['move'] = {...booking!['move']! as Json, 'answer': answer};

  Json _wholeVan(int people, int fare) => {
    'id': 'b1', 'reference': 'BK-VAN', 'tripId': 't1', 'product': 'PRIVATE_HIRE', 'type': 'WHOLE_VEHICLE', 'passengerCount': people,
    'status': 'PENDING_PAYMENT', 'company': 'Nila Travels', 'vehicle': 'Toyota Hiace', 'from': colombo, 'to': jaffna, 'pickup': _on, 'dropoff': _off,
    'departsAt': _on['at'], 'arrivesAt': _off['at'], 'createdAt': DateTime.now().toUtc().toIso8601String(),
    'heldUntil': DateTime.now().add(const Duration(minutes: 8)).toUtc().toIso8601String(), 'fare': fare, 'cashPossible': cashPossible, 'paymentMethod': 'ONLINE', 
    'refundSteps': [{'hoursBefore': 72, 'percent': 100}, {'hoursBefore': 48, 'percent': 80}, {'hoursBefore': 12, 'percent': 70}, {'hoursBefore': 0, 'percent': 50}], 'passengers': [{'fullName': 'Priya Test', 'phone': '+94771234567'}],
  };

  Json get _on => {'id': 's1', 'latitude': 6.93, 'longitude': 79.86, 'kind': 'PICKUP', 'at': leaves.toIso8601String(), 'place': colombo};
  Json get _off => {'id': 's2', 'latitude': 9.66, 'longitude': 80.01, 'kind': 'DROPOFF', 'at': leaves.add(const Duration(hours: 8)).toIso8601String(), 'place': jaffna};

  Json _offer(String id, {String product = 'RETURN_TRIP', bool ac = true, int price = 4800}) => {
    'id': id, 'product': product, 'vehicle': 'Toyota Hiace $id', 'brand': 'Toyota', 'categoryId': 'k1', 'company': 'Nila Travels',
    'airConditioned': ac, 'features': <Object?>[], 'seats': 5, 'freeSeats': 3, 'luggagePieces': 4, if (seatsSold) 'seatPrice': price, 'wholeVehiclePrice': 65000,
    'from': colombo, 'to': jaffna, 'pickup': _on, 'dropoff': _off, 'refundSteps': [{'hoursBefore': 72, 'percent': 100}, {'hoursBefore': 48, 'percent': 80}, {'hoursBefore': 12, 'percent': 70}, {'hoursBefore': 0, 'percent': 50}], if (id == 't1') 'rating': {'average': 4.8, 'reviews': 62},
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
    final input = options.data is String ? jsonDecode(options.data as String) as Json : options.data as Json? ?? const <String, Object?>{};
    switch ((options.method, options.path.replaceFirst('/api/v1', ''))) {
      case (_, '/auth/refresh' || '/auth/otp/verify'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case (_, '/auth/otp/request'):
        return (202, {'resendAfterSeconds': 60, 'validForSeconds': 300});
      case (_, '/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
      case ('GET', '/notifications/unread'):
        return (200, {'count': alerts.where((alert) => alert['read'] == false).length});
      case ('GET', '/notifications'):
        alertsLanguage = options.queryParameters['language'] as String?;
        return (200, [for (final alert in alerts) {...alert}]);
      case ('POST', '/notifications/read'):
        readUntil = input['until'] as String?;
        for (final alert in alerts) {
          alert['read'] = true;
        }
        return (204, null);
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
      case (_, '/trips/t1/reviews'):
        return (200, {
          'company': 'Nila Travels', 'rating': {'average': 4.8, 'reviews': 62},
          'reviews': [
            {'author': 'Anu S.', 'rating': 4, 'praise': ['CLEAN_VAN', 'ON_TIME'], 'comment': 'Very friendly', 'at': '2026-12-20T10:00:00Z'},
            {'author': '', 'rating': 5, 'praise': <Object?>[], 'at': '2026-12-19T10:00:00Z'},
          ],
        });
      case (_, '/bookings/to-review'):
        return (200, [if (finished && review == null) 'b1']);
      case ('POST', '/bookings/b1/review'):
        review = {...input, 'at': DateTime.now().toUtc().toIso8601String()};
        return (201, review);
      case (_, '/bookings/b1/review'):
        return review == null ? (404, {'code': 'REVIEW_NOT_FOUND'}) : (200, review);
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
          'heldUntil': DateTime.now().add(const Duration(minutes: 8)).toUtc().toIso8601String(), 'seatPrice': 4800, 'type': 'SEAT', 'passengerCount': 2, 'fare': 9600, 'cashPossible': cashPossible, 'paymentMethod': 'ONLINE',
          'refundSteps': [{'hoursBefore': 72, 'percent': 100}, {'hoursBefore': 48, 'percent': 80}, {'hoursBefore': 12, 'percent': 70}, {'hoursBefore': 0, 'percent': 50}],
          'passengers': [
            for (final person in input['passengers']! as List)
              {...person as Json, 'seat': '${person['seatNo']}'}..remove('gender'),
          ],
        };
        return (201, booking);
      case ('POST', '/bookings/full-van'):
        keys.add(options.headers['Idempotency-Key'] as String);
        return (201, booking = _wholeVan(input['passengers']! as int, 65000));
      case ('GET', '/private-hires/requests'):
        return (200, [?request]);
      case ('POST', '/private-hires/requests'):
        final on = DateTime.parse(input['departsAt']! as String);
        return (201, request = {
          ...input, 'id': 'r1', 'status': 'OPEN', 'from': colombo, 'to': jaffna, 'arrivesAt': on.add(const Duration(hours: 8)).toIso8601String(),
          'distanceKm': 396, 'answersUntil': DateTime.now().add(const Duration(hours: 24)).toUtc().toIso8601String(),
          'pricesUntil': DateTime.now().add(const Duration(hours: 36)).toUtc().toIso8601String(), 'quotes': <Object?>[],
        });
      case ('GET', '/private-hires/requests/r1'):
        return (200, request);
      case ('POST', '/private-hires/requests/r1/cancel'):
        return (200, request!..['status'] = 'CANCELLED');
      case ('POST', '/private-hires/quotes/q1/accept'):
        acceptedBy = input['fullName'] as String;
        booking = _wholeVan(8, 52000);
        return (200, {'bookingId': 'b1'});
      case ('GET', '/bookings'):
        return (200, [?booking]);
      case ('GET', '/bookings/b1'):
        return (200, booking);
      case ('POST', '/bookings/b1/cancel'):
        if (booking!['cancellation'] case {'refund': final num refund}) {
          if (input['refund'] != refund) return (409, {'code': 'REFUND_CHANGED'});
          giveBack(refund, 'PASSENGER_CANCELLED');
          booking!.remove('cancellation');
        }
        return (200, booking!..['status'] = 'CANCELLED');
      case ('POST', '/bookings/b1/cash'):
        if (refuseOnce) {
          refuseOnce = false;
          return (409, {'code': 'TOO_MANY_CASH'});
        }
        paidDriver = input['transferNotice'] as String?;
        booking!.addAll({'status': 'CONFIRMED', 'registrationNumber': 'PY-1234', 'driver': 'S. Kumar'});
        return (200, payCash());
      case ('GET', '/bookings/b1/cash'):
        return (200, payCash(received: 5000));
      case ('GET', '/bookings/b1/refunds'):
        return (200, refunds);
      case ('GET', '/bookings/b1/change/trips' || '/ticket-holds/RH-TEST-2345/trips'):
        tripsOn = options.queryParameters['date'] as String?;
        return (200, _changeTrips);
      case ('POST', '/bookings/b1/change' || '/ticket-holds/RH-TEST-2345/use'):
        if (refuseOnce) {
          refuseOnce = false;
          return (409, {'code': 'PRICE_CHANGED'});
        }
        return (200, _changed(input));
      case ('POST', '/bookings/b1/hold'):
        booking!['status'] = 'CANCELLED';
        return (200, booking!['ticketHold'] = hold());
      case ('GET', '/ticket-holds'):
        return (200, holds);
      case ('GET', '/bookings/b1/move/trips'):
        return (200, [
          for (final (id, company) in [('t8', 'Sitha Cabs'), ('t9', 'Valvai Tours')])
            {'tripId': id, 'company': company, 'vehicle': 'Toyota Hiace', 'departsAt': _on['at'], 'arrivesAt': _off['at'], 'freeSeats': 7},
        ]);
      case ('POST', '/bookings/b1/move/accept'):
        return (200, _answered('ACCEPTED'));
      case ('POST', '/bookings/b1/move/other-trip'):
        if (refuseOnce) {
          refuseOnce = false;
          return (409, {'code': 'TRIP_NOT_POSSIBLE'});
        }
        accepted = input;
        return (200, _answered('OTHER_TRIP')..['company'] = 'Valvai Tours');
      case ('POST', '/bookings/b1/move/refuse'):
        giveBack((booking!['move']! as Json)['refund']! as num, 'MOVE_REFUSED');
        return (200, _answered('REFUSED')..['status'] = 'CANCELLED');
      case ('GET', '/bookings/b1/additional-charges'):
        return (200, [?charge]);
      case ('POST', '/additional-charges/c1/approve'):
        return (200, charge!..['status'] = 'APPROVED');
      case ('POST', '/additional-charges/c1/reject'):
        return (200, charge!..['status'] = 'REJECTED');
      case ('POST', '/payments/initialize'):
        accepted = input;
        return (200, {'id': 'y1', 'bookingId': 'b1', 'service': 'VAN', 'amount': 9600, 'status': 'INITIATED', 'test': true});
      case ('POST', '/payments/y1/test-result'):
        final paid = input['paid'] == true;
        if (paid && accepted?['chargeId'] != null) charge!['status'] = 'PAID';
        if (paid) booking!.addAll({'status': 'CONFIRMED', 'registrationNumber': 'PY-1234', 'driver': 'S. Kumar'});
        return (200, {'id': 'y1', 'bookingId': 'b1', 'service': 'VAN', 'amount': 9600, 'status': paid ? 'SUCCESS' : 'FAILED', 'test': true});
      case ('GET', '/bookings/b1/tracking'):
        looked++;
        return (200, {
          'from': colombo, 'to': jaffna, 'dropoff': jaffna, 'departsAt': leaves.toIso8601String(), 'company': 'Nila Travels', 'vehicle': 'Toyota Hiace',
          'registrationNumber': 'PY-1234', 'driver': 'S. Kumar', 'now': now, 'ticket': 'ticket $looked',
          'stops': [
            {'place': colombo, 'latitude': 6.93, 'longitude': 79.86, 'at': leaves.toIso8601String()},
            {'place': jaffna, 'latitude': 9.66, 'longitude': 80.01, 'at': leaves.add(const Duration(hours: 8)).toIso8601String()},
          ],
        });
      case (final method, '/bookings/b1/share'):
        if (method != 'GET') shared = method == 'POST';
        return (200, {if (shared) 'link': 'https://test/follow#secret'});
      case ('GET', '/help'):
        return (200, tickets);
      case ('POST', '/help'):
        return (201, ticket(input['topic']! as String, booking: input['bookingId'] as String?, text: input['text'] as String?));
      case ('POST', '/help/emergency'):
        if (helpDown) return (500, {'code': 'INTERNAL_ERROR'});
        return (200, ticket('EMERGENCY', booking: input['bookingId'] as String?));
      case ('GET', '/help/h1'):
        return (200, tickets.first);
      case ('POST', '/help/h1/messages'):
        (tickets.first['messages']! as List).add({'staff': false, 'text': input['text'], 'at': DateTime.now().toUtc().toIso8601String()});
        return (200, tickets.first..['status'] = 'OPEN');
      case ('GET', '/bookings/b1/tickets'):
        if (booking!['type'] == 'WHOLE_VEHICLE') return (200, [{'reference': 'TK-VAN', 'qr': 'secret', 'status': 'ISSUED'}]);
        return (200, [
          for (final seat in [3, 4]) {'reference': 'TK-$seat', 'qr': 'secret-$seat', 'seatNo': seat, 'status': 'ISSUED'},
        ]);
    }
    fail('No answer for ${options.method} ${options.path}');
  }

  @override
  void close({bool force = false}) {}
}

class FakeSocket implements WebSocketChannel, WebSocketSink {
  final server = StreamController<Object?>();
  final sent = <Object?>[];

  @override
  Stream<Object?> get stream => server.stream;

  @override
  WebSocketSink get sink => this;

  @override
  Future<void> get ready async {}

  @override
  void add(Object? message) => sent.add(message);

  @override
  Future<void> close([int? closeCode, String? closeReason]) async => unawaited(server.close());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

  final sockets = <FakeSocket>[];
  String? texted;
  final called = <String>[];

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
          liveSocketProvider.overrideWithValue((address) {
            expect('$address', 'ws://test/api/v1/live');
            sockets.add(FakeSocket());
            return sockets.last;
          }),
          sendTextProvider.overrideWithValue((text) async => texted = text),
          callProvider.overrideWithValue((number) async => called.add(number)),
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

  testScreen('notifications are counted, listed and seen, and open their booking', (tester) async {
    backend.moved();
    final newest = backend.alert('MOVED', link: 'BOOKING', linkId: 'b1', ago: const Duration(minutes: 5));
    backend.alerts.addAll([
      newest,
      backend.alert('SOMETHING_NEW', ago: const Duration(hours: 3)),
      backend.alert('CAR_BOOKED', audience: 'CAR_OWNER', link: 'CAR_TRIP', read: true, ago: const Duration(days: 3)),
    ]);
    await open(tester, language: 'ta');
    expect(find.bySemanticsLabel(RegExp('2 புதியவை')), findsOneWidget);
    await tap(tester, find.text('அறிவிப்பு'));
    expect(backend.alertsLanguage, 'ta');
    expect(DateTime.parse(backend.readUntil!), DateTime.parse(newest['createdAt']! as String));
    expect(find.text('5 நிமி'), findsOneWidget);
    expect(find.text('3 மணி'), findsOneWidget);
    // They keep their mark while the page is open, but are not counted any more.
    expect(find.bySemanticsLabel(RegExp('புதியது')), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('புதியவை')), findsNothing);
    await tap(tester, find.text('About MOVED'));
    expect(find.textContaining('Jana Travels'), findsWidgets);
    await close(tester);
  });

  test('every notification of a passenger opens a page of the app', () {
    String? opens(NotificationLink link, [NotificationAudience audience = NotificationAudience.passenger]) =>
        passengerAlerts.open(Notification(audience: audience, code: 'X', createdAt: DateTime.now(), id: 'n1', link: link, linkId: 'x1', read: false, text: '', title: ''));
    expect(opens(NotificationLink.booking), '/bookings/x1');
    expect(opens(NotificationLink.hireRequest), '/hire/x1');
    expect(opens(NotificationLink.earnings, NotificationAudience.carOwner), '/share/payouts');
    expect(opens(NotificationLink.vehicle), isNull);
  });

  testScreen('a passenger finds a van, chooses seats, logs in, pays and gets tickets', (tester) async {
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
    expect(find.text('Choose one.'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).at(2), 'Anu Test');
    await tester.enterText(find.byType(TextField).at(3), '077 555 0187');
    await tap(tester, find.text('Man').first);
    await tap(tester, find.text('Man').last);
    await tap(tester, button('Continue to payment'));
    expect(find.textContaining('for a woman only'), findsOneWidget);
    await tap(tester, find.text('Woman').last);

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

  testScreen('seats can be given up, and the time can run out', (tester) async {
    await open(tester, location: '/trips/t1/people?people=1&seats=3&on=s1&off=s2');
    await tap(tester, find.text('Man'));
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

  testScreen('a passenger hires a full van at its fixed price', (tester) async {
    await open(tester);
    await tap(tester, find.text('Full Van Hire'));
    for (final (field, place) in [('From', 'Colombo'), ('To', 'Jaffna')]) {
      await tap(tester, find.text(field));
      await tap(tester, find.text(place).last);
    }
    await tap(tester, button('Find full vans'));
    expect(find.text('Full vans at a fixed price: 2'), findsOneWidget);
    await tap(tester, find.text('Toyota Hiace t1'));
    expect(find.text('Only your group travels'), findsOneWidget);
    await tap(tester, button('Hire the full van'));
    await tester.enterText(find.byType(TextField).first, '6');
    await tap(tester, button('Continue to payment'));
    expect(find.text('This van does not have enough seats.'), findsOneWidget);
    expect(backend.keys, isEmpty);
    await tester.enterText(find.byType(TextField).first, '5');
    await tap(tester, button('Continue to payment'));

    expect(find.textContaining('This van is held for 7:'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    await tap(tester, button('Pay LKR 65,000'));
    expect(backend.accepted?['transferNotice'], isNull);
    await tap(tester, button('Payment works'));
    expect(find.text('Your van is booked'), findsOneWidget);
    await tap(tester, button('Show my tickets'));
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Full van'), findsOneWidget);
    await close(tester);
  });

  testScreen('a passenger asks owners for a price, accepts one and can stop asking', (tester) async {
    await open(tester, location: '/hire?people=8');
    await tap(tester, button('Send to owners'));
    expect(find.text('Choose two different places.'), findsOneWidget);
    expect(find.text('Choose a time at least 3 hours from now.'), findsOneWidget);
    expect(backend.request, isNull);

    final day = Format.isoDay(Format.today().add(const Duration(days: 2)));
    await open(tester, location: '/hire?from=p1&to=p2&people=8&date=$day');
    await tap(tester, find.text('Pickup time'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byTooltip('Large bags: 1'));
    await tester.enterText(find.byType(TextField), 'A breakfast stop, please.');
    await tap(tester, button('Send to owners'));
    // Eight in the morning in Sri Lanka.
    expect(backend.request!['departsAt'], '${day}T02:30:00.000Z');
    expect(backend.request!['largeBags'], 1);
    expect(find.textContaining('No price yet.'), findsOneWidget);

    backend.answer();
    await open(tester, location: '/my-trips');
    expect(find.text('Prices for you: 1'), findsOneWidget);
    await tap(tester, find.text('See the prices'));
    expect(find.text('Included: Fuel, Tolls, Waiting, hours: 1'), findsOneWidget);
    expect(find.text('You pay extra: Parking, LKR 1,200 for each extra waiting hour'), findsOneWidget);
    await tap(tester, button('Accept'));
    await tap(tester, button('Continue to payment'));
    expect(backend.acceptedBy, 'Priya Test');
    expect(button('Pay LKR 52,000'), findsOneWidget);

    await open(tester, location: '/hire/r1');
    await tap(tester, find.text('Stop asking'));
    expect(backend.request!['status'], 'CANCELLED');
    expect(find.text('See the prices'), findsNothing);
    await close(tester);
  });

  testScreen('an extra charge is paid only after the passenger approves it', (tester) async {
    backend.hired();
    await open(tester, location: '/my-trips');
    await tap(tester, find.text('See and answer'));
    expect(find.text('LKR 53,500'), findsOneWidget);
    expect(find.textContaining('Pay LKR'), findsNothing);
    await tap(tester, button('Approve LKR 1,500'));
    await tap(tester, button('Pay LKR 1,500'));
    expect(backend.accepted?['chargeId'], 'c1');
    await tap(tester, button('Payment works'));
    expect(find.text('Paid'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    backend.hired();
    await open(tester, location: '/bookings/b1/extras/c1');
    await tap(tester, find.text('Do not approve'));
    expect(find.text('Not approved'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await open(tester, location: '/my-trips');
    expect(find.text('See and answer'), findsNothing);
    await close(tester);
  });

  testScreen('a moved passenger accepts, takes another trip, or refuses', (tester) async {
    backend.moved();
    await open(tester, location: '/my-trips');
    await tap(tester, button('See the change and answer'));
    expect(find.text('You have been moved to Jana Travels'), findsWidgets);
    expect(find.text('1, 2 → 3, 4'), findsOneWidget);
    expect(find.text('LKR 0'), findsOneWidget);
    await tap(tester, button('OK, show my new ticket'));
    expect(find.text('TK-3'), findsOneWidget);
    await open(tester, location: '/bookings/b1/move');
    expect(find.textContaining('you have already answered'), findsOneWidget);

    backend.moved();
    backend.refuseOnce = true;
    await open(tester, location: '/bookings/b1/move');
    await tap(tester, find.text('Choose another trip'));
    await tap(tester, find.textContaining('Valvai Tours'));
    await tap(tester, button('Take this trip'));
    expect(find.text('This trip can no longer be chosen. Choose again.'), findsOneWidget);
    await tap(tester, button('Take this trip'));
    expect(backend.accepted, {'tripId': 't9'});
    expect(find.text('Your new trip is booked'), findsOneWidget);

    backend.moved(refund: 9000);
    await open(tester, location: '/bookings/b1/move');
    await tap(tester, find.text('No, refund me'));
    expect(find.text('LKR 600'), findsOneWidget);
    expect(find.textContaining('There is no fee'), findsNothing);
    await tap(tester, button('Refund LKR 9,000'));
    expect(find.text('You refused the move'), findsWidgets);
    expect(find.text('LKR 9,000'), findsOneWidget);
    await close(tester);
  });

  testScreen('a passenger cancels a paid booking and follows the refund', (tester) async {
    backend.moved();
    backend.booking!
      ..remove('move')
      ..['cancellation'] = {'refund': 4800, 'fee': 4800, 'percent': 50, 'until': DateTime.now().toUtc().toIso8601String()};
    await open(tester, location: '/my-trips');
    await tap(tester, find.text('Details'));
    await tap(tester, find.text('Cancel this booking'));
    expect(find.text('LKR 9,600'), findsOneWidget);
    expect(find.textContaining('You get 50% back if you cancel until'), findsOneWidget);
    await tap(tester, button('Cancel and refund LKR 4,800'));
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('On its way to you'), findsOneWidget);
    expect(find.text('You cancelled the booking'), findsOneWidget);
    expect(find.textContaining('No real money moves'), findsOneWidget);

    backend.refunds.clear();
    await open(tester, location: '/bookings/b1');
    expect(find.text('No refund is due for this booking.'), findsOneWidget);
    await close(tester);
  });

  testScreen('a passenger moves the seats to a cheaper and to a dearer trip', (tester) async {
    backend.paid();
    await open(tester, location: '/bookings/b1');
    await tap(tester, find.text('Move, hold or cancel'));
    expect(find.text('You get 70% back now'), findsOneWidget);
    await tap(tester, find.text('Move my seats'));
    expect(find.text('Vans with 2 free seats'), findsOneWidget);
    expect(find.text('LKR 1,600'), findsOneWidget);
    await tap(tester, find.text('New date'));
    await tap(tester, find.text('OK'));
    expect(backend.tripsOn, Format.isoDay(Format.today()));
    backend.refuseOnce = true;
    await tap(tester, button('Move my seats'));
    expect(find.text('The price has changed. Look at it again.'), findsOneWidget);
    await tap(tester, button('Move my seats'));
    expect(backend.accepted, {'tripId': 't8', 'price': 8000});
    expect(find.text('Your seats are moved'), findsOneWidget);

    backend.paid();
    await open(tester, location: '/bookings/b1/change/trips');
    await tap(tester, find.textContaining('LKR 5,500'));
    await tap(tester, button('Pay LKR 1,400 and move'));
    expect(find.text('Already paid'), findsOneWidget);
    expect(find.text('Until you pay, your old seats stay yours.'), findsOneWidget);
    await tap(tester, find.byType(Checkbox));
    expect(button('Pay LKR 1,400'), findsOneWidget);
    await close(tester);
  });

  testScreen('a passenger holds a ticket and uses the token later', (tester) async {
    backend.paid();
    await open(tester, location: '/bookings/b1/change');
    await tap(tester, find.text('Hold my ticket'));
    await tap(tester, button('Hold my ticket'));
    expect(find.text('RH-TEST-2345'), findsOneWidget);
    expect(find.text('On hold'), findsOneWidget);
    await open(tester, location: '/bookings/b1');
    await tap(tester, find.text('Show the token'));
    await open(tester, location: '/my-trips');
    await tap(tester, find.text('Use a ticket token'));
    await tester.enterText(find.byType(TextField), 'RH-OTHER');
    await tap(tester, button('Find vans'));
    expect(find.text('We do not find this token in your account.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'rh-test-2345');
    await tap(tester, button('Find vans'));
    backend.booking!['status'] = 'CONFIRMED';
    await tap(tester, button('Book with my token'));
    expect(backend.accepted, {'tripId': 't8', 'price': 8000});
    expect(find.text('Your seats are moved'), findsOneWidget);

    backend.holds.single['status'] = 'EXPIRED';
    await open(tester, location: '/tokens/RH-TEST-2345');
    expect(find.text('Time is over'), findsOneWidget);
    expect(button('Choose a new date'), findsNothing);
    await close(tester);
  });

  testScreen('moving and holding end before the departure', (tester) async {
    backend.paid(open: false);
    await open(tester, location: '/bookings/b1/change');
    expect(find.textContaining('Ended at'), findsNWidgets(2));
    await tap(tester, find.text('Hold my ticket'));
    expect(find.text('Change this booking'), findsOneWidget);
    await tap(tester, find.text('Cancel and get a refund'));
    expect(find.text('Cancel this booking?'), findsOneWidget);
    await close(tester);
  });

  testScreen('a passenger books with cash to the driver, and cancels without a refund', (tester) async {
    backend.cashPossible = true;
    await open(tester, location: '/trips/t1/people?people=1&seats=3&on=s1&off=s2');
    await tap(tester, find.text('Man'));
    await tap(tester, button('Continue to payment'));
    await tap(tester, find.text('Cash to the driver'));
    expect(find.text('Pay LKR 9,600 when you board'), findsOneWidget);
    expect(tester.widget<FilledButton>(button('Tick the box above to book')).onPressed, isNull);
    await tap(tester, find.byType(Checkbox));
    backend.refuseOnce = true;
    await tap(tester, button('Book my seats'));
    expect(find.textContaining('3 open bookings with cash'), findsOneWidget);
    await tap(tester, button('Book my seats'));
    expect(backend.paidDriver, '2026-12');
    expect(find.text('Your seats are booked'), findsOneWidget);
    expect(find.text('Bring LKR 4,600 in cash'), findsOneWidget);
    expect(find.textContaining('Receipt RC-TEST: LKR 5,000'), findsOneWidget);

    backend.booking!['cancellation'] = {'refund': 0, 'fee': 0, 'percent': 100, 'until': DateTime.now().toUtc().toIso8601String()};
    await open(tester, location: '/bookings/b1/cancel');
    expect(find.textContaining('You pay nothing'), findsOneWidget);
    expect(find.text('You get back'), findsNothing);
    await close(tester);
  });

  testScreen('a passenger follows the van live and sends the link to family', (tester) async {
    backend.hired();
    sockets.clear();
    await open(tester, location: '/bookings/b1');
    await tap(tester, find.text('Follow the van'));
    expect(find.textContaining('The trip has not started yet.'), findsOneWidget);
    expect(sockets.single.sent, ['ticket 1']);

    Json road(double latitude, int late) => {
      'state': 'ON_THE_ROAD', 'lateMinutes': late, 'arrivesAt': backend.leaves.add(Duration(hours: 8, minutes: late)).toIso8601String(),
      'position': {'latitude': latitude, 'longitude': 80.1, 'accuracyM': 8, 'at': DateTime.now().toUtc().toIso8601String()},
    };
    sockets.last.server.add(jsonEncode(road(7.5, 5)));
    await tester.pumpAndSettle();
    expect(find.text('Your van is on the way'), findsOneWidget);
    expect(find.text('5 min late'), findsOneWidget);
    expect(find.textContaining('seconds ago'), findsOneWidget);
    MapPlace? van() => tester.widget<RouteMap>(find.byType(RouteMap)).at;
    expect(van()!.latitude, 7.5);

    // A broken connection comes back by itself, and the map stays.
    backend.now = road(8.5, 0);
    await sockets.last.server.close();
    await tester.pump(const Duration(seconds: 1));
    expect(van()!.latitude, 7.5);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(van()!.latitude, 8.5);
    expect(find.text('On time'), findsOneWidget);
    expect(sockets.last.sent, ['ticket 2']);

    await tap(tester, find.text('Send the link'));
    expect(texted, 'https://test/follow#secret');
    await tap(tester, find.text('Stop sharing'));
    expect(backend.shared, isFalse);
    expect(find.text('Stop sharing'), findsNothing);

    for (final locale in Texts.supportedLocales) {
      await open(tester, location: '/bookings/b1/track', language: locale.languageCode);
      expect(find.byType(RouteMap), findsOneWidget);
      await checkScreen(tester, locale.languageCode);
    }

    sockets.last.server.add(jsonEncode({'state': 'ENDED'}));
    await tester.pumpAndSettle();
    expect(find.byType(RouteMap), findsNothing);
    final asked = backend.looked;
    await tester.pump(const Duration(seconds: 30));
    expect(backend.looked, asked);
    await close(tester);
  });

  testScreen('a van that was hired cannot be booked by the seat', (tester) async {
    backend.seatsSold = false;
    await open(tester, location: '/trips/t1');
    expect(find.textContaining('This trip cannot be booked any more.'), findsOneWidget);
    await close(tester);
  });

  testScreen('own bookings are hidden without a login', (tester) async {
    await open(tester, location: '/my-trips', loggedIn: false);
    expect(find.byType(FilledButton), findsOneWidget);
    await close(tester);
  });

  testScreen('an emergency shows the numbers first, and a call also alerts the team', (tester) async {
    called.clear();
    backend.hired();
    await open(tester, location: '/my-trips');
    await tap(tester, find.text('Get help'));
    await tap(tester, find.text('Emergency'));
    expect(called, isEmpty);
    expect(backend.tickets, isEmpty);
    await tap(tester, button('Call the police, 119'));
    expect(called, ['119']);
    expect((backend.tickets.single['topic'], backend.tickets.single['bookingId']), ('EMERGENCY', 'b1'));
    expect(find.text('Our team has your alert.'), findsOneWidget);
    expect(find.text('Alert our team without a call'), findsNothing);
    await close(tester);
  });

  testScreen('the call does not wait for a team that cannot be reached', (tester) async {
    called.clear();
    backend.helpDown = true;
    await open(tester, location: '/help');
    await tap(tester, find.text('Emergency'));
    await tester.tap(button('Call an ambulance, 1990'));
    await tester.pump();
    expect(called, ['1990']);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Our team did not get your alert. Please call.'), findsOneWidget);
    backend.helpDown = false;
    await tap(tester, find.text('Alert our team without a call'));
    expect(find.text('Our team has your alert.'), findsOneWidget);
    await close(tester);
  });

  testScreen('the numbers are there without logging in', (tester) async {
    called.clear();
    await open(tester, location: '/help', loggedIn: false);
    await tap(tester, find.text('Emergency'));
    await tap(tester, button('Call the police, 119'));
    expect(called, ['119']);
    expect(backend.tickets, isEmpty);
    expect(find.text('Sign in or register'), findsOneWidget);
  });

  testScreen('a passenger reads what others say about a company', (tester) async {
    const query = 'from=p1&to=p2&people=2';
    await open(tester, location: '/trips?$query', loggedIn: false);
    expect(find.text('Nila Travels, 4.8 (62)'), findsOneWidget);
    expect(find.text('Nila Travels, new owner'), findsOneWidget);
    await open(tester, location: '/trips/t1?$query', loggedIn: false);
    await tap(tester, find.text('Rating 4.8, from 62 trips'));
    expect(find.text('Anu S.'), findsOneWidget);
    expect(find.text('A passenger'), findsOneWidget);
    expect(find.text('Very friendly'), findsOneWidget);
    expect(find.text('Clean van'), findsOneWidget);
  });

  testScreen('a passenger rates a finished trip once', (tester) async {
    backend.hired();
    await open(tester, location: '/my-trips');
    expect(find.text('Rate this trip'), findsNothing);
    backend.booking!['status'] = 'COMPLETED';
    backend.finished = true;
    await open(tester, location: '/my-trips');
    await tap(tester, button('Rate this trip'));
    expect(tester.widget<FilledButton>(button('Send rating')).onPressed, isNull);
    await tap(tester, find.byTooltip('Good'));
    expect(find.text('Good'), findsOneWidget);
    await tap(tester, find.text('Safe driving'));
    await tester.enterText(find.byType(TextField), 'We arrived early');
    await tester.pumpAndSettle();
    await tap(tester, button('Send rating'));
    expect(backend.review, containsPair('praise', ['SAFE_DRIVING']));
    expect((backend.review!['rating'], backend.review!['comment']), (4, 'We arrived early'));
    expect(find.text('Thank you for your rating.'), findsOneWidget);
    expect(button('Send rating'), findsNothing);
    await open(tester, location: '/my-trips');
    expect(find.text('Rate this trip'), findsNothing);
  });

  testScreen('a passenger asks for help about a trip and reads the answer', (tester) async {
    backend.hired();
    await open(tester, location: '/help?booking=b1');
    await tap(tester, find.text('Something I left in the van'));
    expect(tester.widget<FilledButton>(button('Send')).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'My blue bag');
    await tester.pumpAndSettle();
    await tap(tester, button('Send'));
    expect((backend.tickets.single['topic'], backend.tickets.single['bookingId']), ('LOST_ITEM', 'b1'));
    expect(find.text('My blue bag'), findsOneWidget);
    (backend.tickets.single['messages']! as List).add({'staff': true, 'text': 'The driver has it.', 'at': DateTime.now().toUtc().toIso8601String()});
    backend.tickets.single['status'] = 'ANSWERED';
    await open(tester, location: '/help');
    await tap(tester, find.text('The driver has it.'));
    expect(find.text('My blue bag'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Thank you');
    await tester.pumpAndSettle();
    await tap(tester, button('Send'));
    expect(find.text('Thank you'), findsOneWidget);
    backend.tickets.single['status'] = 'CLOSED';
    await open(tester, location: '/help/h1');
    expect(find.byType(TextField), findsNothing);
  });

  testScreen('every screen fits a small phone in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const query = 'from=p1&to=p2&people=2&on=s1&off=s2&seats=3,5';
    for (final language in ['en', 'ta', 'si']) {
      backend = FakeBackend();
      await open(tester, language: language, location: '/trips/t1/people?$query');
      backend.alerts.add(backend.alert('MOVED'));
      final texts = lookupTexts(Locale(language));
      await tester.enterText(find.byType(TextField).at(2), 'Anu Test');
      await tester.enterText(find.byType(TextField).at(3), '0775550187');
      await tap(tester, find.text(texts.genderMan).first);
      await tap(tester, find.text(texts.genderWoman).last);
      await tap(tester, button(texts.whoPay));
      expect(find.text(texts.payTitle), findsOneWidget);
      for (final path in ['/', '/trips?$query', '/trips/t1?$query', '/trips/t1/seats?$query', '/trips/t1/stops?$query', '/my-trips', '/alerts', '/bookings/b1', '/bookings/b1/tickets']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      backend.booking = backend._wholeVan(5, 65000);
      backend._answer(RequestOptions(method: 'POST', path: '/private-hires/requests', data: {
        'departsAt': backend.leaves.toIso8601String(), 'passengers': 8, 'largeBags': 4, 'airConditioned': true, 'note': 'Breakfast',
      }));
      backend.answer();
      for (final path in ['/full-van?$query', '/full-van/t1?$query', '/full-van/t1/book?$query', '/hire?$query', '/hire/r1', '/hire/r1/accept/q1', '/my-trips', '/bookings/b1/pay', '/bookings/b1', '/bookings/b1/tickets']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      backend.hired();
      for (final path in ['/my-trips', '/bookings/b1', '/bookings/b1/extras/c1']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      backend.booking!['status'] = 'COMPLETED';
      backend.finished = true;
      for (final path in ['/my-trips', '/trips/t1/reviews', '/bookings/b1/rate']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      await tap(tester, find.byTooltip(texts.vanRateStar5));
      await tap(tester, button(texts.vanRateSend));
      expect(find.text(texts.vanRateThanks), findsOneWidget);
      await checkScreen(tester, '$language rated');
      backend.hired();
      backend.ticket('EMERGENCY', booking: 'b1');
      backend.ticket('DRIVER_OR_VAN', text: 'A long story about the driver and the van that does not fit into one line');
      for (final path in ['/help?booking=b1', '/help/new?topic=BOOKING&booking=b1', '/help/h1']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      await open(tester, language: language, location: '/help');
      await tap(tester, find.text(texts.helpEmergency).first);
      await checkScreen(tester, '$language emergency');
      backend.moved();
      for (final path in ['/my-trips', '/bookings/b1/move', '/bookings/b1/move/other', '/bookings/b1/move/refuse']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      backend.booking!['cancellation'] = {'refund': 4800, 'fee': 4800, 'percent': 50, 'until': DateTime.now().toUtc().toIso8601String()};
      await open(tester, language: language, location: '/bookings/b1/cancel');
      await checkScreen(tester, '$language cancel');
      backend.paid();
      backend.hold();
      for (final path in ['/my-trips', '/bookings/b1/change', '/bookings/b1/change/trips', '/bookings/b1/hold', '/tokens/RH-TEST-2345', '/use-token', '/use-token/RH-TEST-2345']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language $path');
      }
      backend.payCash();
      for (final path in ['/bookings/b1', '/bookings/b1/cancel', '/bookings/b1/move', '/bookings/b1/move/other', '/bookings/b1/move/refuse']) {
        await open(tester, language: language, location: path);
        await checkScreen(tester, '$language cash $path');
      }
      backend.booking = {...backend._wholeVan(5, 65000), 'cashPossible': true};
      await open(tester, language: language, location: '/bookings/b1/pay');
      await tap(tester, find.text(texts.cashDriver));
      expect(find.text(texts.cashBookVan), findsOneWidget);
      await checkScreen(tester, '$language cash choice');
      backend.moved();
      backend.giveBack(4800, 'MOVE_REFUSED');
      backend._answered('REFUSED')['status'] = 'CANCELLED';
      await open(tester, language: language, location: '/bookings/b1');
      await checkScreen(tester, '$language refused');
      await open(tester, language: language, location: '/trips?$query');
      await tap(tester, find.text(texts.findFilters));
      expect(find.text(texts.findShow('2')), findsOneWidget);
    }
    await close(tester);
  });
}
