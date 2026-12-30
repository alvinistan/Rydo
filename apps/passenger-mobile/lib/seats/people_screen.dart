import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart';
import 'data.dart';
import 'parts.dart';

/// Loads the person, so that the first seat is filled in already.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numbers = (query['seats'] ?? '').split(',');
    final seats = trip.seats.where((seat) => numbers.contains('${seat.seatNo}')).toList();
    final me = ref.watch(meProvider);
    if (me.value case final me?) return _People(trip, seats, query, me);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).whoTitle)),
      body: Center(child: Loaded(me, retry: () => ref.invalidate(meProvider), builder: (_) => const SizedBox.shrink())),
    );
  }
}

class _Traveller {
  _Traveller({String? name, String? phone}) : name = TextEditingController(text: name), phone = TextEditingController(text: phone);

  final TextEditingController name;
  final TextEditingController phone;
  bool woman = false;
}

class _People extends ConsumerStatefulWidget {
  const _People(this.trip, this.seats, this.query, this.me);

  final TripOfferDetail trip;
  final List<TripSeat> seats;
  final Map<String, String> query;
  final Me me;

  @override
  ConsumerState<_People> createState() => _PeopleState();
}

class _PeopleState extends ConsumerState<_People> with Saving {
  late final List<TripSeat> _seats = widget.seats;
  late final _people = [
    for (final (i, _) in _seats.indexed) i == 0 ? _Traveller(name: widget.me.fullName, phone: widget.me.phone) : _Traveller(),
  ];
  bool _checked = false;

  /// One key for each version of the form, so that a second try after a lost answer cannot book twice.
  String _key = _newKey();

  static String _newKey() {
    final random = Random.secure();
    return [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
  }

  @override
  get changes => bookingsProvider;

  @override
  void dispose() {
    for (final person in _people) {
      person.name.dispose();
      person.phone.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() => _key = _newKey());

  bool _needsWoman(int i) => _seats[i].ladies && !_people[i].woman;

  Future<void> _book() async {
    setState(() => _checked = true);
    for (final (i, person) in _people.indexed) {
      if (person.name.text.trim().isEmpty || parseMobileNumber(person.phone.text) == null || _needsWoman(i)) return;
    }
    late Booking booking;
    final booked = await run(() async {
      try {
        booking = await ref.read(apiProvider).bookings.bookSeats(
          idempotencyKey: _key,
          body: SeatBookingInput(
            tripId: widget.trip.offer.id,
            pickupStopId: widget.query['on']!,
            dropoffStopId: widget.query['off']!,
            passengers: [
              for (final (i, person) in _people.indexed)
                BookingPassengerInput(
                  seatNo: _seats[i].seatNo,
                  fullName: person.name.text.trim(),
                  phone: parseMobileNumber(person.phone.text)!,
                  woman: person.woman,
                ),
            ],
          ),
        );
      } catch (e) {
        // A refusal is final for this key. After a lost connection the same key finds the booking, if there is one.
        if (errorCode(e) != null) _key = _newKey();
        ref.invalidate(offerProvider(widget.trip.offer.id));
        rethrow;
      }
    });
    // The seats are held now, so "back" must not lead to the seat map.
    if (booked && mounted) context.go('/bookings/${booking.id}/pay');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.whoTitle,
      footer: [
        FilledButton(onPressed: busy || _seats.isEmpty ? null : _book, child: Text(texts.whoPay)),
        TextButton(onPressed: busy ? null : () => context.pop(), child: Text(texts.ownBack)),
      ],
      children: [
        for (final (i, person) in _people.indexed)
          Panel(
            title: texts.seatOne(_seats[i].label),
            children: [
              Entry(
                person.name,
                label: texts.fullName,
                capitals: TextCapitalization.words,
                onChanged: _changed,
                error: _checked && person.name.text.trim().isEmpty ? texts.errorFullName : null,
              ),
              Entry(
                person.phone,
                label: texts.phoneNumber,
                keyboard: TextInputType.phone,
                maxLength: 20,
                onChanged: _changed,
                error: _checked && parseMobileNumber(person.phone.text) == null ? texts.errorPhone : null,
              ),
              if (_seats[i].ladies)
                CheckboxListTile(
                  value: person.woman,
                  onChanged: (woman) {
                    person.woman = woman!;
                    _changed();
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(texts.whoWoman),
                  subtitle: _checked && _needsWoman(i) ? Text(texts.whoWomanNeeded, style: const TextStyle(color: AppColors.danger)) : null,
                ),
            ],
          ),
        Text(texts.whoPrivacy, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}
