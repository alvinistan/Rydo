import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../seats/parts.dart';
import '../seats/pay_screen.dart' show TestPayment;
import '../seats/refund_screens.dart' show Refunds;
import '../seats/search.dart' show address;
import 'data.dart';
import 'parts.dart';
import 'photos.dart';
import 'price_screens.dart' show PriceOfferScreen;
import 'refund_screens.dart' show CarCancelledScreen;
import 'words.dart';

String seatsText(Texts texts, Iterable<String> labels) => labels.length == 1 ? texts.seatOne(labels.first) : texts.seatMany(labels.join(', '));

RouteLines carRoute(CarBooking booking) =>
    RouteLines(from: booking.pickup.place, leaves: booking.pickup.at, to: booking.dropoff.place, arrives: booking.dropoff.at);

/// The seats of a private car. There are only a few, so they stand in a row and not on a plan.
/// With an agreed price, exactly the seats that it was agreed for can be booked.
class SeatPicker extends ConsumerStatefulWidget {
  const SeatPicker(this.detail, this.query, {super.key, this.agreed});

  final CarOfferDetail detail;
  final Map<String, String> query;
  final CarPriceOffer? agreed;

  @override
  ConsumerState<SeatPicker> createState() => _SeatPickerState();
}

class _SeatPickerState extends ConsumerState<SeatPicker> {
  final _picked = <int>{};

  Future<void> _go(String step, List<CarSeat> chosen) async {
    final path = address('/cars/${widget.detail.offer.id}/$step', {...widget.query, 'seats': chosen.map((seat) => seat.seatNo).join(',')});
    if (await isLoggedIn(context, ref) && mounted) await context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    // A seat that somebody else has taken in the meantime falls out of the choice.
    final chosen = [
      for (final seat in widget.detail.seats)
        if (seat.free && _picked.contains(seat.seatNo)) seat,
    ];
    final agreed = widget.agreed;
    final ready = agreed == null ? chosen.isNotEmpty : chosen.length == agreed.seats;
    return Panel(
      title: texts.seatChooseButton,
      children: [
        if (agreed != null) Text(texts.offerExact('${agreed.seats}'), style: const TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final seat in widget.detail.seats) _seat(texts, seat, chosen.contains(seat))]),
        Semantics(
          liveRegion: true,
          child: Line(
            chosen.isEmpty ? texts.seatNoneChosen : seatsText(texts, chosen.map((seat) => seat.label)),
            Format.of(context).money((agreed?.seatPrice ?? widget.detail.offer.seatPrice) * chosen.length),
            big: true,
          ),
        ),
        FilledButton(onPressed: ready ? () => _go('book', chosen) : null, child: Text(texts.rideBook, textAlign: TextAlign.center)),
        if (agreed == null && widget.detail.lowestOffer != null)
          OutlinedButton(onPressed: ready ? () => _go('offer', chosen) : null, child: Text(texts.offerMake, textAlign: TextAlign.center)),
        Note(texts.rideHoldNote),
      ],
    );
  }

  Widget _seat(Texts texts, CarSeat seat, bool mine) {
    final state = mine
        ? texts.seatYours
        : seat.free
        ? texts.seatFree
        : seat.offered
        ? texts.seatBooked
        : texts.rideKept;
    final (back, ink) = mine ? (AppColors.blue, Colors.white) : (seat.free ? Colors.white : AppColors.line, seat.free ? AppColors.navy : AppColors.muted);
    return Semantics(
      button: true,
      enabled: seat.free,
      selected: mine,
      label: '${texts.seatOne(seat.label)}, $state',
      excludeSemantics: true,
      onTap: seat.free ? () => _pick(seat, mine) : null,
      child: Material(
        color: back,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: mine ? AppColors.blue : seat.free ? AppColors.muted : AppColors.line, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: seat.free ? () => _pick(seat, mine) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 84, minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(seat.label, style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w600)),
                  Text(state, style: TextStyle(color: ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _pick(CarSeat seat, bool mine) => setState(() => mine ? _picked.remove(seat.seatNo) : _picked.add(seat.seatNo));
}

/// Where the passengers get on and off, and who they are. After this the seats are held.
class CarCheckoutScreen extends ConsumerWidget {
  const CarCheckoutScreen(this.id, this.query, {super.key});

  final String id;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(carOfferProvider(id));
    final me = ref.watch(meProvider);
    final agreed = query['offer'] == null ? null : priceOfferProvider((id: query['offer']!, owner: false));
    final offer = agreed == null ? null : ref.watch(agreed);
    if ((detail.value, me.value) case (final detail?, final me?) when offer == null || offer.value != null) {
      return offer == null || isAgreed(offer.requireValue)
          ? _Checkout(detail, query, me, offer?.requireValue)
          : PriceOfferScreen(offer.requireValue.id, owner: false);
    }
    final AsyncValue<Object> failed = detail.value == null ? detail : (me.value == null ? me : offer!);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).stopsTitle)),
      body: Center(
        child: Loaded<Object>(
          failed,
          retry: () => ref.invalidate(detail.value == null ? carOfferProvider(id) : (me.value == null ? meProvider : agreed!)),
          explain: rideErrorText,
          builder: (_) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

typedef _Traveller = ({TextEditingController name, TextEditingController phone});

class _Checkout extends ConsumerStatefulWidget {
  const _Checkout(this.detail, this.query, this.me, this.agreed);

  final CarOfferDetail detail;
  final Map<String, String> query;
  final Me me;
  final CarPriceOffer? agreed;

  @override
  ConsumerState<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<_Checkout> with Saving {
  late final List<CarSeat> _seats = () {
    final numbers = (widget.query['seats'] ?? '').split(',');
    return widget.detail.seats.where((seat) => numbers.contains('${seat.seatNo}')).toList();
  }();
  late final List<_Traveller> _people = [
    for (final (i, _) in _seats.indexed)
      (name: TextEditingController(text: i == 0 ? widget.me.fullName : null), phone: TextEditingController(text: i == 0 ? widget.me.phone : null)),
  ];
  late String _on = _known(widget.query['on'], (stop) => stop.pickup) ?? widget.detail.offer.pickup.id;
  late String _off = _known(widget.query['off'], (stop) => stop.dropoff) ?? widget.detail.offer.dropoff.id;

  /// What this person saw when the screen opened. If the owner changes the price now, the server says so.
  late final num _price = widget.agreed?.seatPrice ?? widget.detail.offer.seatPrice;
  bool _allWomen = false;
  bool _checked = false;

  /// One key for each version of the form, so that a second try after a lost answer cannot book twice.
  String _key = newKey();

  List<CarTripStop> get _stops => widget.detail.stops;

  String? _known(String? id, bool Function(CarTripStop stop) fits) => _stops.where((stop) => stop.id == id && fits(stop)).firstOrNull?.id;

  int _place(String id) => _stops.indexWhere((stop) => stop.id == id);

  bool get _women => widget.detail.offer.wishes.contains(CarOfferWishesItem.womenOnly);

  @override
  get changes => carBookingsProvider;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  @override
  void dispose() {
    for (final person in _people) {
      person.name.dispose();
      person.phone.dispose();
    }
    super.dispose();
  }

  void _change([VoidCallback? change]) => setState(() {
    change?.call();
    _key = newKey();
  });

  void _getOn(String id) => _change(() {
    _on = id;
    // Nobody gets off before getting on.
    if (_place(_off) <= _place(id)) _off = _stops.last.id;
  });

  Future<void> _book() async {
    setState(() => _checked = true);
    if (_women && !_allWomen) return;
    if (_people.any((person) => person.name.text.trim().isEmpty || parseMobileNumber(person.phone.text) == null)) return;
    late CarBooking booking;
    final booked = await run(() async {
      try {
        booking = await ref.read(apiProvider).carSharingBookings.bookCarSeats(
          idempotencyKey: _key,
          body: CarBookingInput(
            tripId: widget.detail.offer.id,
            pickupStopId: _on,
            dropoffStopId: _off,
            seatPrice: _price,
            offerId: widget.agreed?.id,
            allWomen: _allWomen,
            passengers: [
              for (final (i, person) in _people.indexed)
                CarBookingPassengerInput(seatNo: _seats[i].seatNo, fullName: person.name.text.trim(), phone: parseMobileNumber(person.phone.text)!),
            ],
          ),
        );
      } catch (e) {
        // A refusal is final for this key. After a lost connection the same key finds the booking, if there is one.
        if (errorCode(e) != null) _key = newKey();
        ref.invalidate(carOfferProvider(widget.detail.offer.id));
        rethrow;
      }
    });
    // The seats are held now, so "back" must not lead to the seats.
    if (booked && mounted) context.go('/car-bookings/${booking.id}/pay');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    Widget tile(CarTripStop stop, String chosen, ValueChanged<String> save) =>
        ChoiceTile(title: format.place(stop.place), detail: format.dayTime(stop.at), chosen: stop.id == chosen, onTap: () => save(stop.id));
    return StepScaffold(
      title: texts.stopsTitle,
      footer: [
        FilledButton(onPressed: busy || _seats.isEmpty ? null : _book, child: Text(texts.whoPay)),
        TextButton(
          onPressed: busy ? null : () => context.canPop() ? context.pop() : context.go('/cars/${widget.detail.offer.id}'),
          child: Text(texts.payChooseAgain),
        ),
      ],
      children: [
        Heading(texts.stopsPickup),
        for (final stop in _stops)
          if (stop.pickup) tile(stop, _on, _getOn),
        Heading(texts.stopsDropoff),
        for (final stop in _stops)
          if (stop.dropoff && _place(stop.id) > _place(_on)) tile(stop, _off, (id) => _change(() => _off = id)),
        Heading(texts.whoTitle),
        for (final (i, person) in _people.indexed)
          Panel(
            title: texts.seatOne(_seats[i].label),
            children: [
              Entry(
                person.name,
                label: texts.fullName,
                capitals: TextCapitalization.words,
                onChanged: _change,
                error: _checked && person.name.text.trim().isEmpty ? texts.errorFullName : null,
              ),
              Entry(
                person.phone,
                label: texts.phoneNumber,
                keyboard: TextInputType.phone,
                maxLength: 20,
                onChanged: _change,
                error: _checked && parseMobileNumber(person.phone.text) == null ? texts.errorPhone : null,
              ),
            ],
          ),
        if (_women)
          CheckboxListTile(
            value: _allWomen,
            onChanged: (all) => _change(() => _allWomen = all!),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(texts.rideAllWomen),
            subtitle: _checked && !_allWomen ? Text(texts.rideAllWomenNeeded, style: const TextStyle(color: AppColors.danger)) : null,
          ),
        Note(texts.rideNames),
      ],
    );
  }
}

/// Shows one own booking of a shared car once it is loaded.
class CarBookingLoader extends ConsumerWidget {
  const CarBookingLoader(this.id, this.builder, {super.key});

  final String id;
  final Widget Function(CarBooking booking) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(carBookingProvider(id));
    if (booking.value case final booking?) return builder(booking);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).rideBooked)),
      body: Center(child: Loaded(booking, retry: () => ref.invalidate(carBookingProvider(id)), explain: rideErrorText, builder: builder)),
    );
  }
}

class CarPayScreen extends ConsumerStatefulWidget {
  const CarPayScreen(this.booking, {super.key});

  final CarBooking booking;

  @override
  ConsumerState<CarPayScreen> createState() => _CarPayScreenState();
}

class _CarPayScreenState extends ConsumerState<CarPayScreen> with Saving {
  late final Timer _clock;
  Payment? _payment;
  String? _news;

  CarBooking get _booking => widget.booking;

  Duration get _left {
    final until = _booking.status == CarBookingStatus.pendingPayment ? _booking.heldUntil : null;
    final left = until?.difference(DateTime.now()) ?? Duration.zero;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  get changes => carBookingProvider(_booking.id);

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  Future<void> _start() async {
    final texts = Texts.of(context);
    late Payment payment;
    final started = await run(() async {
      payment = await ref.read(apiProvider).payments.startPayment(
        body: PaymentInput(bookingId: _booking.id, service: PaymentInputService.carSharing),
      );
    });
    if (!started) return;
    // Only the test payment exists. The page of a payment company opens here once there is one.
    setState(() {
      _payment = payment.test ? payment : null;
      _news = payment.test ? null : texts.payNotYet;
    });
  }

  Future<void> _finish(bool paid) async {
    final texts = Texts.of(context);
    late Payment payment;
    final done = await run(() async {
      payment = await ref.read(apiProvider).payments.finishTestPayment(id: _payment!.id, body: TestPaymentResult(paid: paid));
      ref.invalidate(carBookingsProvider);
    });
    if (!done || !mounted) return;
    if (payment.status == PaymentStatus.success) return context.go('/car-bookings/${_booking.id}');
    setState(() {
      _payment = null;
      _news = payment.status == PaymentStatus.failed ? texts.payFailed : texts.payTooLate;
    });
  }

  Future<void> _giveUp() async {
    final done = await run(() async {
      await ref.read(apiProvider).carSharingBookings.cancelCarBooking(id: _booking.id);
      ref.invalidate(carBookingsProvider);
    });
    if (done && mounted) context.go('/my-car-rides');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    if (_booking.status == CarBookingStatus.confirmed || _booking.status == CarBookingStatus.completed) return CarBookedScreen(_booking);
    final news = _news == null
        ? null
        : Semantics(liveRegion: true, child: Text(_news!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)));
    final seconds = _left.inSeconds;
    if (_left == Duration.zero && !busy) return _over(texts, news);
    return StepScaffold(
      title: texts.payTitle,
      top: ColoredBox(
        color: const Color(0xFFFDF0D8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            texts.payHeld('${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}'),
            style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      footer: [
        if (_payment == null) FilledButton(onPressed: busy ? null : _start, child: Text(texts.payButton(format.money(_booking.total)))),
        TextButton(onPressed: busy ? null : _giveUp, child: Text(texts.payGiveUp)),
      ],
      children: [
        ?news,
        if (_payment != null) TestPayment(busy: busy, onEnd: _finish),
        Panel(children: [Text('${_booking.car}, ${_booking.owner}', style: const TextStyle(fontWeight: FontWeight.w600)), carRoute(_booking)]),
        Panel(
          children: [
            Line(texts.payYourSeats, _booking.passengers.map((person) => person.seat).join(', ')),
            Line(texts.payLine('${_booking.passengers.length}', format.money(_booking.seatPrice)), format.money(_booking.fare)),
            if (_booking.fee > 0) Line(texts.rideFee, format.money(_booking.fee)),
            const Divider(height: 1),
            Line(texts.payTotal, format.money(_booking.total), big: true),
            Note(texts.ridePriceFixed),
            Note(texts.rideCancelTerms('${_booking.freeCancellationHours}', '${_booking.lateRefundPercent}')),
          ],
        ),
      ],
    );
  }

  Widget _over(Texts texts, Widget? news) => StepScaffold(
    title: texts.payTitle,
    footer: [
      FilledButton(
        onPressed: () => context.go(address('/cars/${_booking.tripId}', {'on': _booking.pickup.id, 'off': _booking.dropoff.id})),
        child: Text(texts.payChooseAgain),
      ),
    ],
    children: [
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: Icon(Icons.schedule, size: 56, color: AppColors.orange),
      ),
      Heading(texts.payOver),
      news ?? Text(texts.payOverHelp),
    ],
  );
}

/// A paid booking with its one ticket.
class CarBookedScreen extends StatelessWidget {
  const CarBookedScreen(this.booking, {super.key});

  final CarBooking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    if (booking.status == CarBookingStatus.cancelled) return CarCancelledScreen(booking);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [
        FilledButton(onPressed: () => context.go('/my-car-rides'), child: Text(texts.rideBooked)),
        TextButton(onPressed: () => context.go('/'), child: Text(texts.goHome)),
      ],
      children: [
        if (booking.ticket case final ticket?) ...[
          Heading(texts.rideTicket),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                spacing: 12,
                children: [
                  QrImageView(data: ticket.qr, size: 220, semanticsLabel: booking.reference),
                  Text(booking.reference, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  Text(seatsText(texts, booking.passengers.map((person) => person.seat))),
                  switch (ticket.status) {
                    CarTicketStatus.issued => Pill(texts.ticketReady, AppColors.greenText),
                    CarTicketStatus.cancelled => Pill(texts.mineCancelled, AppColors.danger),
                    CarTicketStatus.boarded => Pill(texts.ticketUsed, AppColors.muted),
                  },
                ],
              ),
            ),
          ),
          Note(texts.rideTicketHelp),
        ],
        Panel(
          children: [
            carRoute(booking),
            if (booking.ownerPhone != null) BookedCarPhoto(booking.id, booking.car),
            Text(booking.car, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (booking.registrationNumber case final plate?)
              Row(
                spacing: 12,
                children: [
                  if (booking.ownerPhone != null) OwnerFace.ofBooking(booking.id, booking.owner),
                  Expanded(child: Text(texts.rideBookedCar(plate, booking.owner))),
                ],
              ),
            if (booking.ownerPhone case final phone?) SelectableText(texts.rideCallOwner(phone)),
            for (final person in booking.passengers) Line(texts.seatOne(person.seat), person.fullName),
            Line(texts.payTotal, Format.of(context).money(booking.total), big: true),
            Note(texts.rideCancelTerms('${booking.freeCancellationHours}', '${booking.lateRefundPercent}')),
          ],
        ),
        if (booking.status == CarBookingStatus.confirmed)
          OutlinedButton.icon(
            onPressed: () => context.push('/car-bookings/${booking.id}/track'),
            icon: const Icon(Icons.location_on_outlined),
            label: Text(texts.rideTrackShow, textAlign: TextAlign.center),
          ),
        if (booking.status == CarBookingStatus.confirmed)
          OutlinedButton(onPressed: () => context.push('/car-bookings/${booking.id}/messages'), child: Text(texts.msgOwner, textAlign: TextAlign.center)),
        if (booking.status == CarBookingStatus.completed)
          FilledButton(
            onPressed: () => context.push('/car-bookings/${booking.id}/rate'),
            child: Text(booking.rateUntil == null ? texts.rateReviews : texts.rateRide),
          ),
        OutlinedButton(onPressed: () => context.push('/car-bookings/${booking.id}/safety'), child: Text(texts.safeTitle)),
        Refunds(booking.id, car: true),
        if (booking.cancellation != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => context.push('/car-bookings/${booking.id}/cancel'),
            child: Text(texts.cancelLink),
          ),
      ],
    );
  }
}

/// Seats that this person has booked in shared cars.
class CarRidesScreen extends ConsumerWidget {
  const CarRidesScreen({super.key});

  static bool _payable(CarBooking booking) =>
      booking.status == CarBookingStatus.pendingPayment && (booking.heldUntil?.isAfter(DateTime.now()) ?? false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(texts.rideBooked)),
      body: SafeArea(
        child: Loaded(
          ref.watch(carBookingsProvider),
          retry: () => ref.invalidate(carBookingsProvider),
          explain: rideErrorText,
          builder: (bookings) {
            final coming = [
              for (final booking in bookings)
                if (_payable(booking) || booking.status == CarBookingStatus.confirmed && booking.arrivesAt.isAfter(DateTime.now())) booking,
            ]..sort((a, b) => a.departsAt.compareTo(b.departsAt));
            final past = bookings.where((booking) => !coming.contains(booking));
            return RefreshIndicator(
              onRefresh: () => ref.refresh(carBookingsProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (bookings.isEmpty) ...[
                    Text(texts.rideBookedNone),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => context.go('/'), child: Text(texts.rideFind)),
                  ],
                  if (coming.isNotEmpty) Heading(texts.mineComing),
                  for (final booking in coming) _card(context, texts, booking),
                  if (past.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: Heading(texts.minePast)),
                  for (final booking in past) _card(context, texts, booking),
                  const SizedBox(height: 16),
                  OutlinedButton(onPressed: () => context.push('/car-offers'), child: Text(texts.offerMine, textAlign: TextAlign.center)),
                  TextButton(onPressed: () => context.go('/my-trips'), child: Text(texts.rideVanTrips, textAlign: TextAlign.center)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Texts texts, CarBooking booking) {
    final payable = _payable(booking);
    final (state, colour) = switch (booking.status) {
      CarBookingStatus.pendingPayment when payable => (texts.mineUnpaid, AppColors.orangeText),
      CarBookingStatus.pendingPayment || CarBookingStatus.expired => (texts.mineExpired, AppColors.muted),
      CarBookingStatus.confirmed => (texts.mineConfirmed, AppColors.greenText),
      CarBookingStatus.completed => (texts.mineCompleted, AppColors.muted),
      CarBookingStatus.cancelled => (texts.mineCancelled, AppColors.muted),
      CarBookingStatus.noShow => (texts.mineMissed, AppColors.muted),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [Text(booking.reference, style: const TextStyle(fontWeight: FontWeight.w600)), Pill(state, colour)],
          ),
          carRoute(booking),
          Note('${seatsText(texts, booking.passengers.map((person) => person.seat))} · ${booking.car}'),
          if (payable) FilledButton(onPressed: () => context.push('/car-bookings/${booking.id}/pay'), child: Text(texts.minePay)),
          if (booking.rateUntil != null)
            FilledButton(onPressed: () => context.push('/car-bookings/${booking.id}/rate'), child: Text(texts.rateRide)),
          if (booking.status == CarBookingStatus.confirmed || booking.status == CarBookingStatus.completed)
            OutlinedButton(onPressed: () => context.push('/car-bookings/${booking.id}'), child: Text(texts.rideTicketShow)),
          if (booking.status == CarBookingStatus.cancelled)
            TextButton(onPressed: () => context.push('/car-bookings/${booking.id}'), child: Text(texts.rideRefundShow)),
        ],
      ),
    );
  }
}
