import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show CheckboxListTile, FilterChip, TextField, TimeOfDay;
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:passenger_mobile/main.dart';
import 'package:passenger_mobile/rides/draft.dart';
import 'package:passenger_mobile/seats/track_screen.dart' show sendTextProvider;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef Json = Map<String, Object?>;

const colombo = {'id': 'p1', 'nameEn': 'Colombo', 'nameTa': 'கொழும்பு', 'nameSi': 'කොළඹ'};
const jaffna = {'id': 'p2', 'nameEn': 'Jaffna', 'nameTa': 'யாழ்ப்பாணம்', 'nameSi': 'යාපනය'};
const vavuniya = {'id': 'p3', 'nameEn': 'Vavuniya', 'nameTa': 'வவுனியா', 'nameSi': 'වවුනියාව'};
const places = {'p1': colombo, 'p2': jaffna, 'p3': vavuniya};

Map<String, Object?> _earning(String state) => {
  'tripId': 'r1', 'departsAt': '2027-01-04T01:30:00Z', 'arrivesAt': '2027-01-04T09:30:00Z', 'from': colombo, 'to': jaffna, 'registrationNumber': 'CAB-1234',
  'bookings': 1, 'movedHere': 0, 'complaints': 0, 'customers': 9000, 'commission': 900, 'moved': 0, 'cash': 0, 'net': 8100, 'state': state,
};

const _payout = {
  'id': 'p1', 'service': 'CAR_SHARING', 'payoutOn': '2027-01-01', 'customers': 9000, 'commission': 900, 'moved': 0, 'cash': 0, 'broughtForward': 0, 'amount': 8100,
  'state': 'PAID', 'reference': 'PO-CAR', 'bank': 'Test Bank', 'accountEndsWith': '4821', 'paidAt': '2027-01-01T08:00:00Z',
};

/// Keeps the trips of one owner, like the real backend does.
class FakeBackend implements HttpClientAdapter {
  bool open = true;
  final rides = <String, Json>{};
  final plans = <String, Json>{};
  Json? booking;
  final messages = <Json>[];

  /// The other place that a passenger asked for.
  Json? asked;

  /// The photos that the app has asked for.
  final photos = <String>[];

  /// The owner and the car are approved.
  bool registered = false;

  /// The payouts of the owner are on hold.
  bool held = false;

  /// Whether the passengers have got on.
  String presence = 'EXPECTED';

  /// What the owner agreed to when the trip was cancelled.
  Object? refundPassengers;
  List<int> taken = [];

  /// One price offer, as the server keeps it.
  Json? offer;

  /// Where the car has been, as the phone of the owner says.
  final spots = <Json>[];
  bool shared = false;

  Json _tracking() {
    final ride = rides['r1']!;
    final stops = (ride['stops']! as List).cast<Json>();
    final driving = ride['status'] == 'IN_PROGRESS';
    return {
      'from': colombo, 'to': jaffna, 'dropoff': jaffna, 'departsAt': ride['departsAt'], 'car': 'Toyota Prius', 'registrationNumber': 'CAB-1234', 'driver': 'R. Nathan',
      'ticket': 'ticket',
      'stops': [
        for (final (stop, latitude) in [(stops.first, 6.93), (stops.last, 9.66)]) {'place': stop['place'], 'latitude': latitude, 'longitude': 80, 'at': stop['at']},
      ],
      'now': {
        'state': driving ? 'ON_THE_ROAD' : ride['status'] == 'PUBLISHED' ? 'WAITING' : 'ENDED',
        if (driving && spots.isNotEmpty) ...{
          'position': {'latitude': spots.last['latitude'], 'longitude': spots.last['longitude'], 'at': DateTime.now().toUtc().toIso8601String()},
          'arrivesAt': stops.last['at'], 'lateMinutes': 5, 'kmLeft': 150, 'nextStop': jaffna,
        },
      },
    };
  }

  /// What the passenger and the owner wrote about each other.
  Json? ofPassenger;
  Json? ofOwner;

  Json _reviews({required bool owner}) {
    final (mine, theirs) = owner ? (ofOwner, ofPassenger) : (ofPassenger, ofOwner);
    return {
      'name': owner ? 'Priya K.' : 'R. Nathan', 'from': colombo, 'to': jaffna, 'departsAt': '2027-01-04T01:30:00Z', 'mine': ?mine,
      if (mine == null) 'until': '2027-01-11T09:30:00Z',
      if (mine != null) 'theirs': ?theirs,
    };
  }

  /// Whose app asks. The server knows it from the login.
  bool asOwner = false;

  String? contact;
  bool blocked = false;
  final List<Json> help = [];

  static Json _ticket(Json asked) => {
    'id': 't1', 'reference': 'HP-1', 'side': 'PASSENGER', 'topic': asked['topic'] ?? 'EMERGENCY', 'status': 'OPEN', 'carBookingId': 'b1', 'createdAt': '2027-01-04T01:30:00Z',
    'messages': [if (asked['text'] case final text?) {'staff': false, 'text': text, 'at': '2027-01-04T01:30:00Z'}],
  };

  /// How the server refuses the next booking.
  String? refusal;

  static DateTime _moment(Object? text) => DateTime.parse(text! as String);

  Json _ride(String id, Json journey, DateTime departs, {String? planId, String status = 'DRAFT'}) {
    Json stop(String key, Object? place, int minutes, {bool pickup = true, bool dropoff = true}) => {
      'id': '$id-$key', 'place': places[place], 'at': departs.add(Duration(minutes: minutes)).toUtc().toIso8601String(), 'pickup': pickup, 'dropoff': dropoff,
    };
    return rides[id] = {
      ...journey, 'id': id, 'reference': 'CT-$id', 'status': status, 'from': places[journey['fromId']], 'to': places[journey['toId']],
      'departsAt': departs.toUtc().toIso8601String(), 'startsFrom': departs.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
      'arrivesAt': departs.add(Duration(minutes: journey['minutes']! as int)).toUtc().toIso8601String(),
      'vehicle': 'Toyota Prius', 'registrationNumber': 'CAB-1234', 'mostSeats': 3, 'bookedSeats': 0, 'heldSeats': 0, 'commissionPercent': 10, 'planId': ?planId,
      'stops': [
        stop('a', journey['fromId'], 0, dropoff: false),
        for (final (index, other as Json) in (journey['stops']! as List).indexed) stop('$index', other['placeId'], other['minutes']! as int),
        stop('z', journey['toId'], journey['minutes']! as int, pickup: false),
      ],
    };
  }

  Json _offer(Json ride) => {
    for (final key in ['id', 'from', 'to', 'seats', 'seatPrice', 'negotiable', 'bags', 'bagKg', 'wishes']) key: ride[key],
    'owner': 'R. Nathan', 'car': 'Toyota Prius', 'year': 2016, 'airConditioned': true, 'transmission': 'AUTOMATIC', 'largeBags': 2, 'freeSeats': (ride['seats']! as int) - taken.length,
    'pickup': (ride['stops']! as List).first, 'dropoff': (ride['stops']! as List).last,
  };

  /// Two seats, asked for by Priya.
  Json _move(String action, String status, {required bool byPassenger, int? price, Object? message}) {
    final now = DateTime.now().toUtc();
    final steps = [...?offer?['steps'] as List?, {'action': action, 'byPassenger': byPassenger, 'seatPrice': ?price, 'message': ?message, 'at': now.toIso8601String()}];
    final each = price ?? offer!['seatPrice']! as int;
    final open = status != 'REFUSED' && status != 'WITHDRAWN';
    return offer = {
      'id': 'o1', 'status': status, 'tripId': 'r1', 'car': 'Toyota Prius', 'owner': 'R. Nathan', 'passenger': 'Priya Kumar', 'from': colombo, 'to': jaffna,
      'departsAt': rides['r1']!['departsAt'], 'seats': 2, 'askedPrice': 4500, 'seatPrice': each, 'total': each * 2,
      if (open) 'until': now.add(const Duration(hours: 12)).toIso8601String(), 'mayCounter': status == 'SENT' || status == 'COUNTERED',
      if (status == 'SENT' || status == 'COUNTERED') 'lowestPrice': 3150, 'commissionPercent': 10, 'steps': steps,
    };
  }

  final List<Json> refunds = [];

  void _giveBack(int amount, String reason) {
    final now = DateTime.now().toUtc().toIso8601String();
    refunds.add({
      'id': 'f1', 'amount': amount, 'paid': booking!['total'], 'reason': reason, 'status': 'SENT', 'extraCharge': false, 'createdAt': now, 'sentAt': now, 'test': true,
    });
  }

  Json _payment(String status) => {
    'id': 'pay1', 'bookingId': 'b1', 'service': 'CAR_SHARING', 'status': status, 'amount': booking!['total'], 'test': true, 'createdAt': '2026-12-30T10:00:00Z',
  };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    await body?.drain<void>();
    if (options.path.contains('photo')) {
      photos.add(options.path.replaceFirst('/api/v1/car-sharing/', ''));
      return ResponseBody.fromBytes(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='), 200);
    }
    final (status, answer) = _answer(options);
    return ResponseBody.fromString(jsonEncode(answer), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  (int, Object?) _answer(RequestOptions options) {
    final input = options.data is String ? jsonDecode(options.data as String) as Json : const <String, Object?>{};
    final path = options.path.replaceFirst('/api/v1', '');
    final parts = path.split('/');
    switch ((options.method, path)) {
      case (_, '/auth/refresh'):
        return (200, {'next': 'DONE', 'accessToken': 'access', 'refreshToken': 'refresh'});
      case (_, '/config'):
        return (200, {'brandName': 'Test Brand', 'languages': ['en', 'ta', 'si'], 'currency': 'LKR', 'timeZone': 'Asia/Colombo'});
      case (_, '/places'):
        return (200, [
          for (final place in places.values) {...place, 'areaEn': 'District', 'type': 'TOWN', 'latitude': 7, 'longitude': 80},
        ]);
      case (_, '/places/p1' || '/places/p2' || '/places/p3'):
        return (200, places[parts.last]);
      case (_, '/routes/travel'):
        return (200, {'distanceKm': 396, 'minutes': 475, 'estimated': true});
      case (_, '/vehicle-catalogue/categories' || '/vehicle-catalogue/features'):
        return (200, <Object?>[]);
      case (_, '/car-sharing/status'):
        return (200, {'open': open});
      case (_, '/car-sharing/owner/trip-choices'):
        return (200, {
          'commissionPercent': 10, 'mostDetourKm': 20,
          'cars': [
            {'id': 'c1', 'title': 'Toyota Prius', 'registrationNumber': 'CAB-1234', 'mostSeats': 3},
            {'id': 'c2', 'title': 'Suzuki Wagon R', 'registrationNumber': 'CAC-5678', 'mostSeats': 2, 'problem': 'CAR_PAPERS_END'},
          ],
        });
      case ('GET', '/car-sharing/owner/trips'):
        return (200, rides.values.toList());
      case ('POST', '/car-sharing/owner/trips'):
        final journey = input['journey']! as Json;
        return (201, [
          _ride('r1', journey, _moment(input['departsAt'])),
          if (input['returnsAt'] case final back?) _ride('r2', {...journey, 'fromId': journey['toId'], 'toId': journey['fromId'], 'stops': <Object?>[]}, _moment(back)),
        ]);
      case ('GET', '/car-sharing/owner/plans'):
        return (200, plans.values.toList());
      case ('POST' || 'PUT', '/car-sharing/owner/plans' || '/car-sharing/owner/plans/w1'):
        final journey = input['journey']! as Json;
        _ride('d1', journey, DateTime.parse('${input['startsOn']}T${input['leaves']}:00+05:30'), planId: 'w1', status: 'PUBLISHED');
        plans['w1'] = {
          ...input, 'id': 'w1', 'active': true, 'vehicle': 'Toyota Prius, CAB-1234', 'places': places.values.toList(),
          'days': [
            {'date': input['startsOn'], 'tripId': 'd1', 'status': 'PUBLISHED', 'seats': 3},
            {'date': input['startsOn'], 'problem': 'BUSY'},
          ],
        };
        return (options.method == 'POST' ? 201 : 200, plans['w1']);
      case ('GET', '/car-sharing/owner/plans/w1'):
        return (200, plans['w1']);
      case ('POST', '/car-sharing/owner/plans/w1/end'):
        plans.clear();
        return (204, null);
      case ('GET', '/car-sharing/trip-days'):
        return (200, [
          {'date': '2027-01-09', 'cars': 4, 'lowestPrice': 3900},
          {'date': '2027-01-10', 'cars': 2, 'lowestPrice': 4100},
        ]);
      case ('GET', '/car-sharing/trips'):
        if (!open) return (409, {'code': 'CAR_SHARING_CLOSED'});
        return (200, [for (final ride in rides.values) if (ride['status'] == 'PUBLISHED') _offer(ride)]);
      case ('GET', '/car-sharing/trips/r1'):
        if (!open) return (409, {'code': 'CAR_SHARING_CLOSED'});
        return (200, {'offer': _offer(rides['r1']!), 'stops': rides['r1']!['stops'], 'features': <Object?>[], 'ownerSince': '2026-12-30', 'lowestOffer': 3150, 'detourKm': 5, 'seats': [
          for (final no in [1, 2, 3, 4]) {'seatNo': no, 'label': '$no', 'offered': no < 4, 'free': no < 4 && !taken.contains(no)},
        ]});
      case ('POST', '/car-sharing/trips/r1/offers'):
        expect(input['seats'], 2);
        return (201, _move('OFFER', 'SENT', byPassenger: true, price: input['seatPrice']! as int, message: input['message']));
      case ('GET', '/car-sharing/trips/r1/place-requests' || '/car-sharing/owner/trips/r1/place-requests'):
        return (200, [?asked]);
      case ('POST', '/car-sharing/trips/r1/place-requests'):
        asked = {'id': 'q1', 'place': places[input['placeId']], 'pickup': input['pickup'], 'status': 'SENT', 'extraKm': 3, 'extraMinutes': 8, 'askedAt': '2027-01-01T01:30:00Z', 'name': 'Priya Kumar'};
        return (201, [asked]);
      case ('POST', '/car-sharing/owner/trips/r1/place-requests/q1/accept'):
        asked!.addAll({'status': 'ACCEPTED', 'stopId': 'r1-a'});
        return (200, [asked]);
      case ('GET', '/car-sharing/offers' || '/car-sharing/owner/offers'):
        return (200, [?offer]);
      case ('GET', '/car-sharing/offers/o1' || '/car-sharing/owner/offers/o1'):
        return (200, offer);
      case ('POST', '/car-sharing/owner/offers/o1/counter'):
        return (200, _move('COUNTER', 'COUNTERED', byPassenger: false, price: input['seatPrice']! as int));
      case ('POST', '/car-sharing/offers/o1/accept'):
        expect(input, {'seatPrice': offer!['seatPrice']});
        return (200, _move('ACCEPT', 'ACCEPTED', byPassenger: true));
      case ('POST', '/car-sharing/owner/offers/o1/refuse'):
        return (200, _move('REFUSE', 'REFUSED', byPassenger: false));
      case ('POST', '/car-sharing/offers/o1/withdraw'):
        return (200, _move('WITHDRAW', 'WITHDRAWN', byPassenger: true));
      case ('GET', '/notifications/unread'):
        return (200, {'count': 0});
      case (_, '/me'):
        return (200, {'id': 'u1', 'fullName': 'Priya Kumar', 'phone': '+94771234567', 'locale': 'en', 'roles': ['PASSENGER']});
      case ('GET', '/bookings' || '/full-van/requests'):
        return (200, <Object?>[]);
      case ('GET', '/car-sharing/bookings'):
        return (200, [?booking]);
      case ('POST', '/car-sharing/bookings'):
        if (refusal case final code?) {
          refusal = null;
          return (409, {'code': code});
        }
        final ride = rides['r1']!;
        final people = (input['passengers']! as List).cast<Json>();
        final each = (input['offerId'] == null ? ride['seatPrice'] : offer!['seatPrice'])! as int;
        if (input['seatPrice'] case final int seen) expect(seen, each);
        final fare = each * people.length;
        final stops = (ride['stops']! as List).cast<Json>();
        Json stop(String key) => stops.firstWhere((stop) => stop['id'] == input[key]);
        taken = [for (final person in people) person['seatNo']! as int];
        booking = {
          'id': 'b1', 'reference': 'CS-TEST123', 'status': 'PENDING_PAYMENT', 'tripId': 'r1', 'car': 'Toyota Prius', 'owner': 'R. Nathan',
          'from': colombo, 'to': jaffna, 'departsAt': ride['departsAt'], 'arrivesAt': ride['arrivesAt'], 'pickup': stop('pickupStopId'), 'dropoff': stop('dropoffStopId'),
          'passengers': [for (final person in people) {...person, 'seat': '${person['seatNo']}'}],
          'seatPrice': each, 'fare': fare, 'fee': 50, 'total': fare + 50, 'freeCancellationHours': 24, 'lateRefundPercent': 50,
          'heldUntil': DateTime.now().add(const Duration(minutes: 8)).toUtc().toIso8601String(), 'createdAt': '2026-12-30T10:00:00Z',
        };
        return (201, booking);
      case ('GET', '/car-sharing/bookings/b1'):
        return (200, booking);
      case ('POST', '/car-sharing/bookings/b1/cancel'):
        taken = [];
        if (booking!['cancellation'] case {'refund': final int refund}) {
          expect(input, {'refund': refund});
          _giveBack(refund, 'PASSENGER_CANCELLED');
        }
        return (200, booking!..['status'] = 'CANCELLED'..remove('cancellation'));
      case ('GET', '/car-sharing/bookings/b1/review'):
        return (200, _reviews(owner: asOwner));
      case ('POST', '/car-sharing/bookings/b1/review'):
        final review = {...input, 'id': asOwner ? 'v2' : 'v1', 'name': asOwner ? 'R. Nathan' : 'Priya K.', 'at': '2027-01-04T10:00:00Z'};
        if (asOwner) {
          ofOwner = review;
        } else {
          ofPassenger = review;
          booking!.remove('rateUntil');
        }
        return (201, _reviews(owner: asOwner));
      case ('GET', '/car-sharing/owner') when registered:
        return (200, {'status': 'VERIFIED', 'emergencyPhone': '+94770000001', 'cars': [{'vehicleId': 'c1', 'status': 'VERIFIED', 'maxSharedSeats': 3}]});
      case ('GET', '/owner') when registered:
        return (200, {
          'id': 'o1', 'type': 'INDIVIDUAL', 'fullName': 'K. Aravinthan', 'displayName': 'K. Aravinthan', 'phone': '+94770000001', 'status': 'VERIFIED',
          'carSharingOnly': true, 'documents': <Object?>[], 'bankAccounts': <Object?>[], 'missing': <Object?>[],
        });
      case ('GET', '/driver/profile') when registered:
        return (200, {
          'id': 'd1', 'company': 'K. Aravinthan', 'joined': true, 'fullName': 'K. Aravinthan', 'phone': '+94770000001', 'verificationStatus': 'VERIFIED',
          'state': 'AVAILABLE', 'leave': <Object?>[], 'documents': <Object?>[], 'missing': <Object?>[],
        });
      case ('GET', '/vehicles') when registered:
        return (200, [
          {
            'id': 'c1', 'companyId': 'o1', 'categoryId': 'k1', 'title': 'Toyota Prius', 'variantId': 'v1', 'variant': '', 'airConditioned': true, 'canTravel': true, 'renewal': false, 'declaredSeats': 4,
            'registrationNumber': 'CAB-1234', 'drivers': <Object?>[], 'seats': <Object?>[], 'photos': <Object?>[], 'missingDocuments': <Object?>[],
            'operatingStatus': 'ACTIVE', 'verificationStatus': 'VERIFIED', 'manufactureYear': 2016, 'passengerSeats': 4, 'features': <String, Object?>{},
            'documents': [
              {'id': 'x', 'type': 'REVENUE_LICENCE', 'status': 'EXPIRED', 'contentType': 'image/jpeg', 'sentAt': '2025-12-30T10:00:00Z', 'expiresOn': '2026-01-01'},
            ],
          },
        ]);
      case ('GET', '/car-sharing/owner/reviews'):
        final open = ofOwner != null && ofPassenger != null;
        return (200, {
          'stars': [0, 0, 0, if (open) 1 else 0, 0], 'reviews': [if (open) ofPassenger], if (open) 'rating': {'average': 4, 'count': 1},
          'toRate': [
            if (ofOwner == null) {'bookingId': 'b1', 'name': 'Priya K.', 'departsAt': '2027-01-04T01:30:00Z', 'until': '2027-01-11T09:30:00Z'},
          ],
        });
      case ('GET', '/car-sharing/trips/r1/owner'):
        return (200, {
          'name': 'R. Nathan', 'since': '2026-12-30', 'rating': {'average': 4.9, 'count': 38}, 'tripsFinished': 40, 'tripsCancelled': 1, 'answerMinutes': 130,
          'reviews': [
            {'id': 'v0', 'name': '', 'rating': 5, 'comment': 'Very safe driver', 'at': '2026-12-20T10:00:00Z'},
          ],
        });
      case ('GET', '/car-sharing/bookings/b1/refunds'):
        return (200, refunds);
      case ('POST', '/car-sharing/owner/trips/r1/bookings/b1/board'):
        presence = 'ON_BOARD';
        return (200, <Object?>[]);
      case ('DELETE', '/car-sharing/owner/trips/r1/bookings/b1/board'):
        presence = 'EXPECTED';
        return (200, <Object?>[]);
      case ('POST', '/car-sharing/owner/trips/r1/tickets'):
        if (input['code'] != 'qr-text') return (404, {'code': 'TICKET_WRONG'});
        if (presence == 'ON_BOARD') return (409, {'code': 'TICKET_USED'});
        presence = 'ON_BOARD';
        return _answer(RequestOptions(method: 'GET', path: '/api/v1/car-sharing/owner/trips/r1/passengers'));
      case ('GET', '/car-sharing/bookings/b1/tracking' || '/car-sharing/owner/trips/r1/tracking'):
        return (200, _tracking());
      case ('GET', '/car-sharing/emergency-contact'):
        return (200, {'phone': ?contact});
      case ('PUT', '/car-sharing/emergency-contact'):
        contact = (jsonDecode(options.data as String) as Json)['phone']! as String;
        return (200, {'status': 'DRAFT', 'emergencyPhone': contact, 'cars': <Json>[]});
      case ('GET', '/car-sharing/blocks'):
        return (200, [if (blocked) {'id': 'u9', 'name': 'R. Nathan'}]);
      case ('POST', '/car-sharing/bookings/b1/block'):
        blocked = true;
        return (204, null);
      case ('DELETE', '/car-sharing/blocks/u9'):
        blocked = false;
        return (204, null);
      case ('POST', '/help' || '/help/emergency'):
        help.add(jsonDecode(options.data as String) as Json);
        return (200, _ticket(help.last));
      case ('GET', '/help/t1'):
        return (200, _ticket(help.last));
      case (final method, '/car-sharing/bookings/b1/messages'):
        if (method == 'POST') messages.add({'id': messages.length + 1, 'mine': true, 'text': input['text'], 'at': '2027-01-04T01:00:00Z'});
        return (200, {
          'bookingId': 'b1', 'booking': 'CS-TEST123', 'tripId': 'r1', 'name': 'K. Aravinthan', 'open': messages.length < 3, 'phone': '+94770000001', 'messages': messages,
        });
      case (final method, '/car-sharing/bookings/b1/share'):
        if (method != 'GET') shared = method == 'POST';
        return (200, {if (shared) 'link': 'https://test/follow-car#secret'});
      case ('POST', '/car-sharing/owner/trips/r1/location'):
        if (rides['r1']!['status'] != 'IN_PROGRESS') return (409, {'code': 'TRIP_NOT_STARTED'});
        spots.addAll((input['points']! as List).cast<Json>());
        return (200, {'nextInSeconds': 0});
      case ('GET', '/car-sharing/owner/payouts'):
        return (200, {
          'nextPayoutOn': '2027-01-08', 'nextAmount': 0, 'broughtForward': 0, 'smallestPayout': 0, 'bank': 'Test Bank', 'accountEndsWith': '4821',
          if (held) 'heldSince': '2026-12-30T20:00:00Z',
          'waiting': [{'trip': _earning('TRIP_NOT_FINISHED'), 'expectedOn': '2027-01-15'}], 'payouts': [{..._payout, if (held) 'state': 'ON_HOLD'}],
        });
      case ('GET', '/car-sharing/owner/payouts/p1'):
        return (200, {'payout': _payout, 'trips': [_earning('READY')]});
      case ('GET', '/car-sharing/owner/earnings'):
        return (200, {
          'coming': 8100, 'earned': 2025,
          'trips': [
            for (final (status, seats, fares, commission) in [('PUBLISHED', 2, 9000, 900), ('CANCELLED', 0, 2250, 225)])
              {
                'tripId': 'r1', 'from': colombo, 'to': jaffna, 'departsAt': rides['r1']!['departsAt'], 'status': status, 'seats': seats, 'fares': fares,
                'commission': commission, 'earns': fares - commission,
              },
          ],
        });
      case ('POST', '/payments/initialize'):
        expect(input, {'bookingId': 'b1', 'service': 'CAR_SHARING'});
        return (200, _payment('INITIATED'));
      case ('POST', '/payments/pay1/test-result'):
        if (input['paid'] != true) return (200, _payment('FAILED'));
        booking!.addAll({
          'status': 'CONFIRMED', 'registrationNumber': 'CAB-1234', 'ownerPhone': '+94770000001', 'ticket': {'qr': 'qr-text', 'status': 'ISSUED'},
          'cancellation': {'refund': 9050, 'fee': 0, 'freeUntil': '2027-01-04T01:30:00Z'},
        });
        rides['r1']!['bookedSeats'] = taken.length;
        return (200, _payment('SUCCESS'));
      case ('GET', '/car-sharing/owner/trips/r1/passengers'):
        return (200, [
          if (booking case {'status': 'CONFIRMED' || 'COMPLETED' || 'NO_SHOW', 'passengers': final List<Object?> people})
            for (final person in people.cast<Json>())
              {...person, 'bookingId': 'b1', 'presence': presence, 'booking': 'CS-TEST123', 'pickup': booking!['pickup'], 'dropoff': booking!['dropoff'], 'seatPrice': 4500},
        ]);
    }
    if (path.startsWith('/car-sharing/owner/trips/')) {
      final ride = rides[parts[4]]!;
      switch ((options.method, parts.length > 5 ? parts[5] : '')) {
        case ('GET', ''):
          return (200, ride);
        case ('PUT', ''):
          return (200, _ride(parts[4], input['journey']! as Json, _moment(input['departsAt'])));
        case ('POST', 'publish'):
          if (!open) return (409, {'code': 'CAR_TRIP_CLOSED'});
          return (200, ride..['status'] = 'PUBLISHED');
        case ('POST', 'unpublish'):
          return (200, ride..['status'] = 'DRAFT');
        case ('POST', 'start'):
          return (200, ride..addAll({'status': 'IN_PROGRESS', 'startedAt': DateTime.now().toUtc().toIso8601String()}));
        case ('POST', 'complete'):
          final absent = input['absent']! as List<Object?>;
          presence = absent.isEmpty ? 'TRAVELLED' : 'ABSENT';
          booking!['status'] = absent.isEmpty ? 'COMPLETED' : 'NO_SHOW';
          return (200, ride..addAll({'status': 'COMPLETED', 'completedAt': DateTime.now().toUtc().toIso8601String()}));
        case ('POST', 'cancel'):
          refundPassengers = input['refundPassengers'];
          return (200, ride..['status'] = 'CANCELLED');
        case ('PUT', 'seats' || 'price'):
          return (200, ride..addAll(input));
      }
    }
    fail('No answer for ${options.method} ${options.path}');
  }

  @override
  void close({bool force = false}) {}
}

class MemoryStore implements SessionStore {
  @override
  Future<String?> read() async => 'refresh';

  @override
  Future<void> save(String refreshToken) async {}

  @override
  Future<void> clear() async {}
}

class FakeGps implements Gps {
  bool granted = true;
  StreamController<Fix>? sky;

  bool get watched => sky?.hasListener ?? false;

  @override
  Future<bool> allowed() async => granted;

  @override
  Future<bool> ask() async => granted = true;

  @override
  Stream<Fix> fixes(Texts texts) => (sky = StreamController()).stream;
}

/// A live connection on which nothing happens.
class QuietSocket implements WebSocketChannel, WebSocketSink {
  final _server = StreamController<Object?>();

  @override
  Stream<Object?> get stream => _server.stream;

  @override
  WebSocketSink get sink => this;

  @override
  Future<void> get ready async {}

  @override
  void add(Object? message) {}

  @override
  Future<void> close([int? closeCode, String? closeReason]) async => unawaited(_server.close());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PlaceName named(Json place) => PlaceName.fromJson(place);

void main() {
  late FakeBackend backend;
  late FakeGps gps;
  String? texted;

  /// The memory of the phone starts empty, unless [again] opens the app once more.
  Future<void> open(WidgetTester tester, String location, {String language = 'en', bool again = false}) async {
    if (!again) SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final preferences = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
    await preferences.setString('language', language);
    final dio = Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = backend;
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          dioProvider.overrideWithValue(dio),
          sessionStoreProvider.overrideWithValue(MemoryStore()),
          gpsProvider.overrideWithValue(gps),
          liveSocketProvider.overrideWithValue((_) => QuietSocket()),
          sendTextProvider.overrideWithValue((text) async => texted = text),
        ],
        child: MobileAppRoot(app, initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  /// Opens a field and takes what is offered: today, or the time shown.
  Future<void> accept(WidgetTester tester, String field) async {
    await tap(tester, find.text(field));
    await tap(tester, find.text('OK'));
  }

  Future<void> place(WidgetTester tester, String field, String name) async {
    await tap(tester, find.text(field));
    await tap(tester, find.text(name).last);
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  setUp(() {
    backend = FakeBackend();
    gps = FakeGps();
  });

  RideDraft draft() => RideDraft()
    ..from = named(colombo)
    ..to = named(jaffna)
    ..day = DateTime(2027, 1, 5)
    ..vehicleId = 'c1';

  test('an arrival or a stop earlier on the clock is on the next day', () {
    final ride = draft()
      ..leaves = const TimeOfDay(hour: 22, minute: 0)
      ..arrives = const TimeOfDay(hour: 5, minute: 30)
      ..stops.addAll([
        StopRow(place: named(vavuniya), time: const TimeOfDay(hour: 3, minute: 0)),
        StopRow(place: named(vavuniya), time: const TimeOfDay(hour: 23, minute: 0)),
      ]);
    final times = ride.times(null)!;
    expect(times.departs, DateTime.utc(2027, 1, 5, 16, 30));
    final journey = ride.journey(times, seats: 3, price: 4500, detour: 5, bags: 1)!;
    expect(journey.minutes, 450);
    expect(journey.stops.map((stop) => stop.minutes), [60, 300]);
    expect((draft()..leaves = const TimeOfDay(hour: 7, minute: 0)).times(475)!.arrives, DateTime.utc(2027, 1, 5, 9, 25));
  });

  test('nothing is sent while something is missing', () {
    final ride = draft()..leaves = const TimeOfDay(hour: 7, minute: 0);
    expect(ride.journey(ride.times(475), seats: 3, detour: 5, bags: 1), isNull, reason: 'no price');
    ride.stops.add(StopRow(place: named(vavuniya)));
    expect(ride.journey(ride.times(475), seats: 3, price: 4500, detour: 5, bags: 1), isNull, reason: 'a stop without a time');
    expect((draft()..to = named(colombo)).samePlace, isTrue);
    expect((draft()..often = Often.weekly).timed, isFalse);
  });

  test('prices and earnings are the same as on the website', () {
    expect([amount('4,500'), amount('4500.50'), amount('0'), amount('4500.505'), amount('abc')], [4500, 4500.5, null, null, null]);
    expect(earnings(4500, 3, 10), (sum: 13500, commission: 1350, rest: 12150));
    expect(earnings(33.33, 1, 12.5), (sum: 33.33, commission: 4.17, rest: 29.16));
  });

  testWidgets('an owner writes a return trip while Car Sharing is closed, and publishes and changes it later', (tester) async {
    backend.open = false;
    await open(tester, '/share/trips');
    expect(find.textContaining('Car Sharing is not open yet.'), findsOneWidget);
    await tap(tester, find.text('Create a trip'));
    await tap(tester, find.text('Publish trip'));
    expect(find.textContaining('Something is still missing.'), findsOneWidget);
    expect(backend.rides, isEmpty);

    await place(tester, 'From', 'Colombo');
    await place(tester, 'To', 'Jaffna');
    await tap(tester, find.text('With a return trip'));
    await accept(tester, 'Date');
    await accept(tester, 'Leaves at');
    expect(find.textContaining('396 km by road'), findsOneWidget);
    await accept(tester, 'Return date');
    await accept(tester, 'Return leaves at');
    await tap(tester, find.text('Add a stop'));
    await place(tester, 'Place', 'Vavuniya');
    await accept(tester, 'Time');
    expect(find.text('The insurance or revenue licence of the car ends before the trip does.'), findsOneWidget);
    await tap(tester, find.text('Toyota Prius, CAB-1234'));
    await type(tester, 'Seats you offer', '4');
    expect(find.text('Enter a number from 1 to 3.'), findsOneWidget);
    await type(tester, 'Seats you offer', '3');
    await tap(tester, find.text('No smoking'));
    await type(tester, 'Price for a seat, LKR', '4,500');
    expect(find.text('LKR 12,150'), findsOneWidget);
    await tap(tester, find.text('Publish trip'));

    expect(find.text('Trips with my car'), findsOneWidget);
    expect(find.text('Draft'), findsNWidgets(2));
    expect(backend.rides['r1'], allOf(containsPair('seatPrice', 4500), containsPair('wishes', ['NO_SMOKING']), containsPair('minutes', 475)));

    // Refused while it is closed, with the reason.
    backend.rides['r1']!['departsAt'] = DateTime.now().add(const Duration(days: 2)).toUtc().toIso8601String();
    await tap(tester, find.text('Colombo to Jaffna'));
    await tap(tester, find.text('Publish trip'));
    expect(find.text('Car Sharing is not open for this day yet.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    backend.open = true;
    await tap(tester, find.text('Publish trip'));
    expect(find.text('Published'), findsOneWidget);

    await type(tester, 'Up to 3', '2');
    await tap(tester, find.text('Change the seats'));
    await type(tester, 'Price for a seat, LKR', '4200');
    await tap(tester, find.text('Change the price'));
    expect(find.text('Your price for each seat: LKR 4,200'), findsOneWidget);
    expect(backend.rides['r1']!['seats'], 2);

    await tap(tester, find.text('Take off sale and change'));
    expect(find.text('Vavuniya'), findsOneWidget);
    await type(tester, 'Longest detour, km', '15');
    await tap(tester, find.text('Save for later'));
    expect(backend.rides['r1'], allOf(containsPair('detourKm', 15), containsPair('seats', 2)));
    expect(find.text('15'), findsOneWidget);
    await tap(tester, find.text('Cancel trip'));
    await tap(tester, find.text('No'));
    expect(backend.rides['r1']!['status'], 'DRAFT');
    await tap(tester, find.text('Cancel trip'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Change the seats'), findsNothing);
  });

  testWidgets('an owner starts, changes and ends a weekly trip', (tester) async {
    await open(tester, '/share/trips');
    await tap(tester, find.text('Create a trip'));
    await place(tester, 'From', 'Colombo');
    await place(tester, 'To', 'Jaffna');
    await tap(tester, find.text('Every week'));
    await accept(tester, 'First day');
    await accept(tester, 'Leaves at');
    await tap(tester, find.text('Toyota Prius, CAB-1234'));
    await type(tester, 'Price for a seat, LKR', '4000');
    await tap(tester, find.text('Publish trip'));
    expect(find.text('Choose at least one day of the week.'), findsOneWidget);
    await tap(tester, find.text('Mon to Fri'));
    await tap(tester, find.widgetWithText(FilterChip, 'Fri'));
    await tap(tester, find.text('Publish trip'));

    expect(find.text('Next days'), findsOneWidget);
    expect(backend.plans['w1'], allOf(containsPair('weekdays', [1, 2, 3, 4]), containsPair('leaves', '07:00')));
    expect(find.text('You or this car have another trip at that time.'), findsOneWidget);
    await tap(tester, find.text('Change the trip'));
    expect(find.text('How often?'), findsNothing);
    await type(tester, 'Price for a seat, LKR', '3900');
    await tap(tester, find.text('Save changes'));
    expect((backend.plans['w1']!['journey']! as Json)['seatPrice'], 3900);
    await tap(tester, find.text('End the weekly trip'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Trips with my car'), findsOneWidget);
    expect(find.text('Weekly trips'), findsNothing);
  });

  void onSale() => backend._ride('r1', {
    'fromId': 'p1', 'toId': 'p2', 'minutes': 475, 'vehicleId': 'c1', 'seats': 3, 'seatPrice': 4500, 'negotiable': true, 'detourKm': 5, 'bags': 1,
    'bagKg': 20, 'wishes': ['NO_SMOKING'], 'stops': [{'placeId': 'p3', 'minutes': 270, 'pickup': true, 'dropoff': true}],
  }, DateTime.now().add(const Duration(days: 2)), status: 'PUBLISHED');

  testWidgets('an owner reads why the team took a trip off sale', (tester) async {
    onSale();
    backend.rides['r1']!['withdrawnReason'] = 'The price is wrong';
    await open(tester, '/share/trips');
    expect(find.text('Off sale'), findsOneWidget);
    await tap(tester, find.text('Colombo to Jaffna'));
    expect(find.text('We took this trip off sale. Passengers who have booked keep their seats.'), findsOneWidget);
    expect(find.text('The price is wrong'), findsOneWidget);
  });

  testWidgets('a passenger finds a car and sees what matters', (tester) async {
    onSale();
    await open(tester, '/');
    await tap(tester, find.text('Car Sharing'));
    await place(tester, 'From', 'Colombo');
    await place(tester, 'To', 'Jaffna');
    await tap(tester, find.byTooltip('Passengers: 2'));
    await tap(tester, find.text('Find a car'));
    expect(find.text('Colombo to Jaffna'), findsOneWidget);
    expect(find.text('Cars with room for 2: 1'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilterChip, 'No smoking'));
    await tap(tester, find.byTooltip('Large bags: 1'));
    expect(find.text('Toyota Prius, 2016'), findsOneWidget);
    expect(find.text('from LKR 3,900'), findsOneWidget);
    await tap(tester, find.text('Cars: 2'));
    expect(find.text('Sun, Jan 10 · Passengers: 2'), findsOneWidget);
    await tap(tester, find.text('Toyota Prius, 2016'));
    for (final text in ['LKR 4,500', 'R. Nathan', 'Automatic', '3 of 3 seats left', 'Not offered']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.textContaining('CAB-1234'), findsNothing);

    backend.open = false;
    await open(tester, '/');
    await tap(tester, find.text('Car Sharing'));
    expect(find.text('Car Sharing opens soon'), findsOneWidget);
    expect(find.text('Find a car'), findsNothing);
    await open(tester, '/cars?from=p1&to=p2');
    expect(find.text('Car Sharing opens soon'), findsOneWidget);
    await open(tester, '/cars/r1');
    expect(find.text('Car Sharing opens soon'), findsOneWidget);
  });

  testWidgets('a passenger books two seats, pays and gets one ticket, and the owner sees who comes', (tester) async {
    onSale();
    backend.rides['r1']!['wishes'] = ['WOMEN_ONLY'];
    await open(tester, '/cars/r1');
    Finder seat(int no) => find.bySemanticsLabel('Seat $no, Free');
    await tap(tester, seat(1));
    await tap(tester, seat(2));
    expect(find.text('Seats 1, 2'), findsOneWidget);
    expect(find.text('LKR 9,000'), findsOneWidget);

    // Somebody else takes seat 1 while the screen is open.
    backend.taken = [1];
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(find.text('LKR 4,500'), findsNWidgets(2));
    await tap(tester, seat(3));
    await tap(tester, find.text('Book these seats'));

    // Everything is needed: both names, a number each, and women only.
    await tap(tester, find.text('Vavuniya').first);
    await tap(tester, find.text('Continue to payment'));
    expect(find.text('Enter the full name.'), findsOneWidget);
    expect(find.textContaining('This owner takes women only.'), findsOneWidget);
    expect(backend.booking, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Full name').last, 'Meena Raj');
    await tester.enterText(find.widgetWithText(TextField, 'Mobile number').last, '0777654321');
    await tap(tester, find.text('All passengers are women'));

    // The owner changes the price at the last moment.
    backend.refusal = 'PRICE_CHANGED';
    await tap(tester, find.text('Continue to payment'));
    expect(find.text('The owner has changed the price. Look at the trip again.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue to payment'));

    expect(backend.booking!['pickup'], containsPair('id', 'r1-0'));
    expect(find.textContaining('Your seats are held'), findsOneWidget);
    expect(find.text('LKR 50'), findsOneWidget);
    await tap(tester, find.text('Pay LKR 9,050'));
    await tap(tester, find.text('Payment fails'));
    expect(backend.booking!['status'], 'PENDING_PAYMENT');
    await tap(tester, find.text('Pay LKR 9,050'));
    await tap(tester, find.text('Payment works'));
    expect(find.text('Your ticket'), findsOneWidget);
    expect(find.text('Car CAB-1234, owner R. Nathan'), findsOneWidget);
    expect(find.textContaining('+94770000001'), findsOneWidget);
    await tap(tester, find.text('My car rides'));
    expect(find.text('Confirmed'), findsOneWidget);
    await tap(tester, find.text('Show my ticket'));
    expect(find.text('CS-TEST123'), findsOneWidget);

    await open(tester, '/share/trips');
    expect(find.text('Toyota Prius, 2 of 3 seats booked'), findsOneWidget);
    await tap(tester, find.text('Colombo to Jaffna'));
    expect(find.text('Meena Raj'), findsOneWidget);
    expect(find.text('+94777654321'), findsOneWidget);
    await type(tester, 'Up to 3', '1');
    expect(find.text('Enter a number from 2 to 3.'), findsOneWidget);
  });

  testWidgets('seats can be given up, and time runs out', (tester) async {
    onSale();
    Future<void> book() async {
      await open(tester, '/cars/r1/book?seats=1');
      await tap(tester, find.text('Continue to payment'));
    }

    await book();
    await tap(tester, find.text('Give up these seats'));
    expect(find.text('Cancelled'), findsOneWidget);
    await tap(tester, find.text('Van bookings are in My trips'));
    await tap(tester, find.text('My car rides'));
    expect(find.text('CS-TEST123'), findsOneWidget);

    await book();
    backend.booking!
      ..['status'] = 'EXPIRED'
      ..remove('heldUntil');
    await open(tester, '/car-bookings/b1/pay');
    expect(find.text('Your time is over'), findsOneWidget);
    await tap(tester, find.text('Choose seats again'));
    expect(find.text('Toyota Prius, 2016'), findsOneWidget);
  });

  testWidgets('both sides agree on a price, and the passenger books exactly those seats at it', (tester) async {
    onSale();
    await open(tester, '/cars/r1');
    Finder seat(int no) => find.bySemanticsLabel('Seat $no, Free');
    await tap(tester, seat(1));
    await tap(tester, seat(2));
    await tap(tester, find.text('Offer your own price'));
    expect(find.text('You can offer between LKR 3,150 and LKR 4,500 for this trip.'), findsOneWidget);
    await type(tester, 'Your price for a seat, LKR', '3000');
    await tap(tester, find.text('Send my offer'));
    expect(backend.offer, isNull);
    await type(tester, 'Your price for a seat, LKR', '3950');
    await tap(tester, find.byTooltip('More'));
    expect(find.text('LKR 8,000'), findsOneWidget);
    await type(tester, 'Message, if you like', 'Small bags only');
    await tap(tester, find.text('Send my offer'));
    expect(find.text('Waiting for an answer'), findsOneWidget);
    expect(find.text('Small bags only'), findsOneWidget);
    expect(find.text('Take my offer back'), findsOneWidget);

    // The owner sees what is left after the commission, and asks for a little more.
    await open(tester, '/share/trips');
    await tap(tester, find.text('Price offers that wait for your answer: 1'));
    await tap(tester, find.text('Priya Kumar'));
    expect(find.text('LKR 7,200'), findsWidgets);
    await type(tester, 'Your price for a seat, LKR', '4200');
    expect(find.text('LKR 7,560'), findsOneWidget);
    await tap(tester, find.text('Send this price'));
    expect(find.text('Waiting for an answer'), findsOneWidget);

    await open(tester, '/my-car-rides');
    await tap(tester, find.text('My price offers'));
    await tap(tester, find.text('R. Nathan'));
    await tap(tester, find.text('Accept LKR 4,200 a seat'));
    await tap(tester, find.text('Choose seats and pay'));
    expect(find.text('Price agreed'), findsOneWidget);
    await tap(tester, seat(1));
    await tap(tester, find.text('Book these seats'));
    expect(find.text('Continue to payment'), findsNothing, reason: 'two seats were agreed');
    await tap(tester, seat(3));
    expect(find.text('Offer your own price'), findsNothing);
    await tap(tester, find.text('Book these seats'));
    await tester.enterText(find.widgetWithText(TextField, 'Full name').last, 'Meena Raj');
    await tester.enterText(find.widgetWithText(TextField, 'Mobile number').last, '0777654321');
    await tap(tester, find.text('Continue to payment'));
    expect(find.text('Pay LKR 8,450'), findsOneWidget);
    expect(backend.booking!['seatPrice'], 4200);
  });

  testWidgets('an offer can be refused or taken back', (tester) async {
    onSale();
    backend._move('OFFER', 'SENT', byPassenger: true, price: 4000);
    // Somebody with an open offer is led to it and cannot make a second one.
    await open(tester, '/cars/r1/offer?seats=1,2');
    await tap(tester, find.text('Take my offer back'));
    await tap(tester, find.text('No'));
    expect(backend.offer!['status'], 'SENT');
    await tap(tester, find.text('Take my offer back'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Taken back'), findsWidgets);
    expect(find.text('Take my offer back'), findsNothing);

    backend.offer = null;
    backend._move('OFFER', 'SENT', byPassenger: true, price: 4000);
    await open(tester, '/share/offers/o1');
    await tap(tester, find.text('Refuse'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Refused'), findsWidgets);
    expect(find.text('Answer with another price'), findsNothing);
  });

  /// Two paid seats on the first trip.
  void paid() {
    onSale();
    backend._answer(RequestOptions(
      method: 'POST', path: '/api/v1/car-sharing/bookings',
      data: jsonEncode({
        'pickupStopId': 'r1-a', 'dropoffStopId': 'r1-z',
        'passengers': [for (final no in [1, 2]) {'seatNo': no, 'fullName': 'Priya Kumar', 'phone': '+94771234567'}],
      }),
    ));
    backend._answer(RequestOptions(method: 'POST', path: '/api/v1/payments/pay1/test-result', data: jsonEncode({'paid': true})));
  }

  testWidgets('a passenger sees what comes back, cancels and follows the refund', (tester) async {
    paid();
    await open(tester, '/car-bookings/b1');
    await tap(tester, find.text('Cancel this booking'));
    expect(find.text('Cancel this booking?'), findsOneWidget);
    await tap(tester, find.text('Keep my booking'));
    expect(backend.booking!['status'], 'CONFIRMED');
    await tap(tester, find.text('Cancel this booking'));
    await tap(tester, find.text('Cancel and refund LKR 9,050'));
    expect(find.text('You cancelled the booking'), findsOneWidget);
    expect(find.text('Your ticket'), findsNothing);
    await tap(tester, find.text('My car rides'));
    await tap(tester, find.text('See the refund'));
    expect(find.text('Sent to your bank'), findsOneWidget);

    backend.refunds.clear();
    backend._giveBack(9050, 'TRIP_CANCELLED');
    await open(tester, '/car-bookings/b1');
    expect(find.text('The trip was cancelled'), findsOneWidget);
  });

  testWidgets('an owner sees the earnings, and is warned before paid seats are cancelled', (tester) async {
    paid();
    await open(tester, '/share/trips');
    await tap(tester, find.text('Earnings with my car'));
    expect(find.text('Paid seats: 2. LKR 9,000, less LKR 900 commission'), findsOneWidget);
    expect(find.text('LKR 2,025'), findsWidgets);
    expect(find.textContaining('Trip not finished'), findsWidgets);
    await tap(tester, find.text('See all payouts'));
    expect(find.text('To Test Bank, ending 4821'), findsOneWidget);
    await tap(tester, find.text('Statement'));
    expect(find.text('PO-CAR'), findsOneWidget);
    expect(find.text('In your bank'), findsWidgets);
    expect(find.textContaining('CAB-1234'), findsOneWidget);
    await open(tester, '/share/trips/r1');
    await tap(tester, find.text('Cancel trip'));
    expect(find.textContaining('They all get the whole price back'), findsOneWidget);
    await tap(tester, find.text('Yes'));
    expect(backend.rides['r1']!['status'], 'CANCELLED');
    expect(backend.refundPassengers, true);
  });

  testWidgets('a passenger writes to the owner until the trip is over', (tester) async {
    paid();
    backend.messages.add({'id': 1, 'mine': false, 'text': 'Two minutes', 'at': '2027-01-04T01:00:00Z'});
    await open(tester, '/car-bookings/b1');
    await tap(tester, find.text('Contact the owner'));
    expect(find.text('Two minutes'), findsOneWidget);
    expect(find.text('Call +94770000001'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' We are at the bus stop ');
    await tester.pump();
    await tap(tester, find.text('Send'));
    expect(find.text('We are at the bus stop'), findsOneWidget);
    backend.messages.add({'id': 3, 'mine': false, 'text': 'I see you', 'at': '2027-01-04T01:01:00Z'});
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('I see you'), findsOneWidget);
    expect(find.text('Send'), findsNothing);
    expect(find.text('You cannot write to each other any more.'), findsOneWidget);
  });

  testWidgets('an owner reads that the payouts are on hold', (tester) async {
    backend.held = true;
    await open(tester, '/share/payouts');
    expect(find.textContaining('on hold since Thu, Dec 31'), findsOneWidget);
    expect(find.text('On hold'), findsOneWidget);
  });

  /// As if time had passed.
  void leaves(Duration from) {
    final at = DateTime.now().add(from);
    String text(DateTime time) => time.toUtc().toIso8601String();
    backend.rides['r1']!.addAll({'departsAt': text(at), 'arrivesAt': text(at.add(const Duration(hours: 8))), 'startsFrom': text(at.subtract(const Duration(hours: 1)))});
  }

  testWidgets('an owner shares the place of the car only during the trip', (tester) async {
    paid();
    leaves(const Duration(minutes: 30));
    gps.granted = false;
    for (final locale in Texts.supportedLocales) {
      await open(tester, '/share/trips/r1/start', language: locale.languageCode);
      expect(tester.takeException(), isNull, reason: locale.languageCode);
    }
    await open(tester, '/share/trips/r1');
    await tap(tester, find.text('Start this trip'));
    expect(find.text('Never on between trips'), findsOneWidget);
    await tap(tester, find.text('Start without the location'));
    expect(backend.rides['r1']!['status'], 'IN_PROGRESS');
    expect(find.text('Your passengers cannot see the car.'), findsOneWidget);
    expect(gps.watched, isFalse);
    await tap(tester, find.text('Turn on the location'));
    expect(gps.watched, isTrue);
    expect(find.text('Passengers can see you'), findsOneWidget);
    gps.sky!.add((latitude: 7.2, longitude: 80.1, accuracy: 9));
    await tester.pumpAndSettle();
    expect(backend.spots.single, containsPair('latitude', 7.2));
    expect(tester.widget<RouteMap>(find.byType(RouteMap)).at!.latitude, 7.2);

    // The app was closed. It goes on from its home page, without a look at the trips.
    await tester.pumpWidget(const SizedBox());
    await open(tester, '/', again: true);
    expect(gps.watched, isTrue);
    gps.sky!.add((latitude: 7.4, longitude: 80.1, accuracy: 9));
    await tester.pumpAndSettle();
    expect(backend.spots.last, containsPair('latitude', 7.4));
    // Finished on the website, and the phone does not know it yet.
    backend.rides['r1']!['status'] = 'COMPLETED';
    gps.sky!.add((latitude: 7.5, longitude: 80.1, accuracy: 9));
    await tester.pumpAndSettle();
    expect(gps.watched, isFalse);
    expect(backend.spots, hasLength(2));
    await tester.pumpWidget(const SizedBox());
    await open(tester, '/', again: true);
    expect(gps.watched, isFalse);
  });

  testWidgets('a passenger follows the car and sends the link to family', (tester) async {
    paid();
    leaves(const Duration(minutes: 30));
    await open(tester, '/car-bookings/b1');
    await tap(tester, find.text('Follow the car'));
    expect(find.textContaining('The car appears here when the owner starts it.'), findsOneWidget);
    await tap(tester, find.text('Send the link'));
    expect(texted, 'https://test/follow-car#secret');
    await tap(tester, find.text('Stop sharing'));
    expect(backend.shared, isFalse);

    backend.rides['r1']!['status'] = 'IN_PROGRESS';
    backend.spots.add({'latitude': 7.2, 'longitude': 80.1});
    for (final locale in Texts.supportedLocales.reversed) {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, '/car-bookings/b1/track', language: locale.languageCode);
      expect(tester.widget<RouteMap>(find.byType(RouteMap)).at!.latitude, 7.2);
      expect(tester.takeException(), isNull, reason: locale.languageCode);
    }
    expect(find.text('Your car is on the way'), findsOneWidget);
    expect(find.text('About 150 km left'), findsOneWidget);
    expect(find.text('5 min late'), findsOneWidget);
    backend.rides['r1']!['status'] = 'COMPLETED';
    await open(tester, '/car-bookings/b1/track');
    expect(find.text('This trip has ended.'), findsOneWidget);
    expect(find.text('Send the link'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a passenger names a contact, raises an emergency, and reports and blocks the owner', (tester) async {
    paid();
    await open(tester, '/car-bookings/b1/safety');
    expect(find.text('Nobody yet. Add somebody you trust.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '077 111 2233');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    expect(backend.contact, '+94771112233');
    await tap(tester, find.text('Emergency').first);
    await tap(tester, find.text('Alert our team without a call'));
    expect(backend.help.single, {'carBookingId': 'b1'});
    expect(find.text('Our team has your alert.'), findsOneWidget);

    await tap(tester, find.text('Report or block'));
    await tap(tester, find.text('Unsafe driving'));
    await tap(tester, find.text('Send report'));
    expect(backend.help.last, {'topic': 'UNSAFE_DRIVING', 'carBookingId': 'b1'});
    expect(backend.blocked, isTrue);
    expect(find.text('Unsafe driving'), findsOneWidget);

    await open(tester, '/car-bookings/b1/safety');
    await tap(tester, find.text('Allow again'));
    expect(backend.blocked, isFalse);

    // The owner chooses from less, and has an emergency for the whole trip.
    leaves(const Duration(minutes: 30));
    await open(tester, '/share/trips/r1');
    await tap(tester, find.text('Report or block').first);
    expect(find.text('Unsafe driving'), findsNothing);
    await tap(tester, find.text('Only block'));
    expect(backend.blocked, isTrue);
    await open(tester, '/share/trips/r1/safety');
    await tap(tester, find.text('Emergency').first);
    await tap(tester, find.text('Alert our team without a call'));
    expect(backend.help.last, {'carTripId': 'r1'});
  });

  testWidgets('an owner marks who gets on, starts and finishes', (tester) async {
    paid();
    await open(tester, '/share/trips/r1');
    expect(find.textContaining('You can start it from'), findsOneWidget);
    expect(find.text('Start this trip'), findsNothing);
    leaves(const Duration(minutes: 30));
    await open(tester, '/share/trips/r1');
    await tap(tester, find.text('Priya Kumar has got on').first);
    expect(find.text('On board'), findsWidgets);
    await tap(tester, find.text('Not on board after all').first);
    expect(find.text('On board'), findsNothing);

    await tap(tester, find.text('Scan ticket'));
    Future<void> see(String code) async {
      tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
      await tester.pumpAndSettle();
    }

    await see('something else');
    expect(find.text('This is not a ticket for this trip.'), findsOneWidget);
    await tap(tester, find.text('Scan again'));
    await see('qr-text');
    expect(find.text('Seat 1: Priya Kumar'), findsOneWidget);
    expect(find.text('Seat 2: Priya Kumar'), findsOneWidget);
    await tap(tester, find.text('Scan the next ticket'));
    await see('qr-text');
    expect(find.text('This ticket has already been checked.'), findsOneWidget);
    await tap(tester, find.text('Back to the list'));
    expect(find.text('On board'), findsWidgets);
    await tap(tester, find.text('Start this trip'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Who did not come?'), findsNothing);
    leaves(const Duration(hours: -9));
    await open(tester, '/share/trips');
    expect(find.text('Please finish this trip'), findsOneWidget);
    backend.presence = 'EXPECTED';
    await open(tester, '/share/trips/r1');
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, find.text('Finish this trip'));
    await tap(tester, find.text('Yes'));
    expect(find.text('Trip finished'), findsOneWidget);
    expect(find.text('Did not come'), findsWidgets);
    expect(backend.booking!['status'], 'NO_SHOW');
  });

  testWidgets('a passenger and an owner rate each other', (tester) async {
    paid();
    backend.booking!.addAll({'status': 'COMPLETED', 'rateUntil': '2027-01-11T09:30:00Z'});
    await open(tester, '/my-car-rides');
    await tap(tester, find.text('Rate this ride'));
    expect(find.text('Choose 1 to 5 stars'), findsOneWidget);
    await tap(tester, find.byTooltip('4 of 5 stars, Good'));
    expect(find.text('Good'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Safe driving');
    await tap(tester, find.text('Send review'));
    expect(backend.ofPassenger, containsPair('comment', 'Safe driving'));
    expect(find.text('Your review'), findsOneWidget);
    expect(find.textContaining('There is no review from the other person'), findsOneWidget);
    backend.asOwner = true;
    await open(tester, '/share/reviews');
    expect(find.text('No reviews yet'), findsOneWidget);
    await tap(tester, find.text('Rate Priya K.'));
    await tap(tester, find.byTooltip('5 of 5 stars, Excellent'));
    await tap(tester, find.text('Send review'));
    expect(find.text('Safe driving'), findsOneWidget);
    await open(tester, '/share/reviews');
    expect(find.text('4.0 (reviews: 1)'), findsOneWidget);
    expect(find.text('Your turn'), findsNothing);
  });

  testWidgets('photos show the car to everybody, and its plate and the owner to somebody who has paid', (tester) async {
    onSale();
    await open(tester, '/cars/r1');
    expect(backend.photos, contains('trips/r1/photos/LEFT'));
    expect(find.bySemanticsLabel('Toyota Prius, 2016: Left side'), findsOneWidget);
    await tap(tester, find.text('Inside, seats'));
    expect(backend.photos.last, 'trips/r1/photos/INSIDE_SEATS');
    expect(find.bySemanticsLabel('Toyota Prius, 2016: Inside, seats'), findsOneWidget);
    expect(backend.photos.where((path) => path.contains('FRONT')), isEmpty);
    expect(backend.photos, contains('trips/r1/owner-photo'));

    backend._answer(RequestOptions(
      method: 'POST', path: '/api/v1/car-sharing/bookings',
      data: jsonEncode({'pickupStopId': 'r1-a', 'dropoffStopId': 'r1-z', 'passengers': [{'seatNo': 1, 'fullName': 'Priya Kumar', 'phone': '+94771234567'}]}),
    ));
    backend.booking!.addAll({'status': 'CONFIRMED', 'registrationNumber': 'CAB-1234', 'ownerPhone': '+94770000001', 'ticket': {'qr': 'qr-text', 'status': 'ISSUED'}});
    await open(tester, '/car-bookings/b1');
    expect(backend.photos, containsAll(['bookings/b1/photos/CAR', 'bookings/b1/photos/OWNER']));
  });

  testWidgets('a passenger asks for another place and the owner agrees', (tester) async {
    onSale();
    await open(tester, '/cars/r1');
    await tap(tester, find.text('Ask for another place'));
    expect(find.textContaining('at most 5 km longer'), findsOneWidget);
    await place(tester, 'Another place', 'Vavuniya');
    await tap(tester, find.text('Ask the owner'));
    expect(find.text('Waiting for an answer'), findsOneWidget);

    await open(tester, '/share/trips/r1');
    expect(find.text('Priya Kumar wants to get on here'), findsOneWidget);
    expect(find.text('About 3 km and 8 minutes more'), findsOneWidget);
    await tap(tester, find.text('Yes'));
    expect(find.text('Priya Kumar wants to get on here'), findsNothing);

    await open(tester, '/cars/r1/place');
    expect(find.text('The car stops there'), findsOneWidget);
    await tap(tester, find.text('Book with this place'));
    expect(find.text('Trip details'), findsOneWidget);
  });

  testWidgets('an approved owner sees what matters first', (tester) async {
    onSale();
    backend.registered = true;
    backend._move('OFFER', 'SENT', byPassenger: true, price: 4000, message: 'Small bags only');
    await open(tester, '/share');
    expect(find.text('Hello, K. Aravinthan'), findsOneWidget);
    expect(find.text('New price offer: LKR 4,000 a seat'), findsOneWidget);
    expect(find.text('Seats in talks: 2'), findsOneWidget);
    expect(find.textContaining('Revenue licence, CAB-1234 ended on'), findsOneWidget);
    await tap(tester, find.text('Your rating'));
    expect(find.text('No reviews yet'), findsOneWidget);
  });

  testWidgets('a passenger reads about the owner before booking', (tester) async {
    onSale();
    await open(tester, '/cars/r1');
    await tap(tester, find.text('See the owner and the reviews'));
    expect(find.text('4.9 (reviews: 38)'), findsOneWidget);
    expect(find.text('2 h'), findsOneWidget);
    expect(find.text('Very safe driver'), findsOneWidget);
  });

  testWidgets('every screen fits a small phone in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    onSale();
    final journey = {for (final key in ['fromId', 'toId', 'minutes', 'vehicleId', 'seats', 'seatPrice', 'negotiable', 'detourKm', 'bags', 'bagKg', 'wishes', 'stops']) key: backend.rides['r1']![key]};
    journey['stops'] = [{'placeId': 'p3', 'minutes': 270, 'pickup': true, 'dropoff': true}];
    backend._answer(RequestOptions(
      method: 'POST', path: '/api/v1/car-sharing/owner/plans',
      data: jsonEncode({'journey': journey, 'weekdays': [1, 2, 3, 4, 5, 6, 7], 'leaves': '07:00', 'startsOn': '2027-01-05'}),
    ));
    backend._answer(RequestOptions(
      method: 'POST', path: '/api/v1/car-sharing/bookings',
      data: jsonEncode({
        'pickupStopId': 'r1-a', 'dropoffStopId': 'r1-z',
        'passengers': [for (final no in [1, 2]) {'seatNo': no, 'fullName': 'Priya Kumar', 'phone': '+94771234567'}],
      }),
    ));
    backend._giveBack(4525, 'TRIP_CANCELLED');
    backend.booking!.addAll({'cancellation': {'refund': 4525, 'fee': 4525, 'freeUntil': '2027-01-04T01:30:00Z'}, 'registrationNumber': 'CAB-1234', 'ownerPhone': '+94770000001', 'ticket': {'qr': 'qr-text', 'status': 'ISSUED'}});
    backend.blocked = true;
    backend.registered = true;
    backend.asked = {'id': 'q1', 'place': vavuniya, 'pickup': true, 'status': 'SENT', 'extraKm': 3, 'extraMinutes': 8, 'askedAt': '2027-01-01T01:30:00Z', 'name': 'Priya Kumar'};
    for (final language in ['en', 'ta', 'si']) {
      final texts = lookupTexts(Locale(language));
      for (final path in ['/share/trips', '/share/trips/new', '/share/trips/r1', '/share/weekly/w1', '/cars?from=p1&to=p2', '/cars/r1', '/cars/r1/book?seats=1,2']) {
        await open(tester, path, language: language);
        expect(tester.takeException(), isNull, reason: '$language $path');
      }
      for (final (status, path) in [('PENDING_PAYMENT', '/car-bookings/b1/pay'), ('CONFIRMED', '/car-bookings/b1'), ('CONFIRMED', '/my-car-rides'), ('CONFIRMED', '/car-bookings/b1/cancel'), ('CONFIRMED', '/car-bookings/b1/safety'), ('CONFIRMED', '/car-bookings/b1/report'), ('CONFIRMED', '/car-bookings/b1/messages'), ('CONFIRMED', '/share/messages/b1'), ('CONFIRMED', '/share/trips/r1/safety'), ('CANCELLED', '/car-bookings/b1'), ('CANCELLED', '/my-car-rides'), ('COMPLETED', '/car-bookings/b1/rate'), ('CONFIRMED', '/share/reviews'), ('CONFIRMED', '/cars/r1/owner'), ('CONFIRMED', '/cars/r1/place'), ('CONFIRMED', '/share/earnings'), ('CONFIRMED', '/share/payouts'), ('CONFIRMED', '/share/payouts/p1')]) {
        backend.booking!['status'] = status;
        await open(tester, path, language: language);
        expect(tester.takeException(), isNull, reason: '$language $path');
      }
      for (final (status, path) in [
        ('SENT', '/share'), ('SENT', '/car-offers'), ('SENT', '/share/offers'), ('SENT', '/share/offers/o1'), ('COUNTERED', '/car-offers/o1'), ('ACCEPTED', '/car-offers/o1'),
        ('ACCEPTED', '/cars/r1?offer=o1'), ('ACCEPTED', '/cars/r1/book?offer=o1&seats=1,2'), ('REFUSED', '/cars/r1/offer?seats=1,2'),
      ]) {
        backend.offer = null;
        backend._move('OFFER', status, byPassenger: true, price: 4000, message: 'Small bags only');
        await open(tester, path, language: language);
        expect(tester.takeException(), isNull, reason: '$language $path $status');
      }
      final ride = backend.rides['r1']!;
      final before = {...ride};
      leaves(const Duration(hours: -9));
      backend.booking!['status'] = 'CONFIRMED';
      for (final status in ['PUBLISHED', 'IN_PROGRESS']) {
        ride['status'] = status;
        await open(tester, '/share/trips/r1', language: language);
        expect(tester.takeException(), isNull, reason: '$language $status');
      }
      await open(tester, '/share/trips/r1/scan', language: language);
      expect(tester.takeException(), isNull, reason: '$language scan');
      ride
        ..clear()
        ..addAll(before);
      await open(tester, '/share/weekly/w1', language: language);
      await tap(tester, find.text(texts.rideEdit));
      expect(find.byType(CheckboxListTile), findsWidgets);
      expect(tester.takeException(), isNull, reason: '$language form');
    }
  });
}
