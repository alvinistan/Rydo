import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart';
import 'car_track_screen.dart';
import 'data.dart';
import 'draft.dart';
import 'form_screen.dart';
import 'parts.dart';
import 'place_screens.dart';
import 'ride_people.dart';
import 'words.dart';

class RideScreen extends ConsumerWidget {
  const RideScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).tripDetailsTitle,
    children: [
      Loaded(
        ref.watch(rideProvider(id)),
        retry: () => ref.invalidate(rideProvider(id)),
        explain: rideErrorText,
        builder: _Details.new,
      ),
    ],
  );
}

class _Details extends ConsumerStatefulWidget {
  const _Details(this.ride);

  final CarTrip ride;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> with Saving {
  late final _seats = TextEditingController(text: '${widget.ride.seats}');
  late final _price = TextEditingController(text: '${widget.ride.seatPrice}');
  late bool _negotiable = widget.ride.negotiable;

  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  CarSharingTripsClient get _trips => ref.read(apiProvider).carSharingTrips;

  @override
  void didUpdateWidget(_Details old) {
    super.didUpdateWidget(old);
    // Changed in the form.
    if (old.ride.seats != widget.ride.seats) _seats.text = '${widget.ride.seats}';
    if (old.ride.seatPrice != widget.ride.seatPrice) _price.text = '${widget.ride.seatPrice}';
    if (old.ride.negotiable != widget.ride.negotiable) _negotiable = widget.ride.negotiable;
  }

  @override
  void dispose() {
    _seats.dispose();
    _price.dispose();
    super.dispose();
  }

  void _edit() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RideFormScreen(ride: widget.ride)));

  Future<void> _change() async {
    if (widget.ride.status == CarTripStatus.draft || await run(() => _trips.unpublishCarTrip(id: widget.ride.id))) _edit();
  }

  Future<void> _cancel(String question) async {
    if (await isSure(context, question)) await run(() => _trips.cancelCarTrip(id: widget.ride.id, body: CarTripCancellation(refundPassengers: widget.ride.bookedSeats > 0)));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final ride = widget.ride;
    final draft = ride.status == CarTripStatus.draft;
    final onSale = ride.status == CarTripStatus.published && ride.departsAt.isAfter(DateTime.now());
    final weekly = ride.planId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Heading(journeyText(context, ride.from, ride.to)),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [Note(format.dayTime(ride.departsAt)), RidePill(ride.status.value, weekly: weekly, offSale: ride.withdrawnReason != null)],
        ),
        if (ride.withdrawnReason case final reason?)
          Panel(
            title: ride.status == CarTripStatus.cancelled ? texts.tripCancelled : texts.rideOffSalePill,
            children: [Text(ride.status == CarTripStatus.cancelled ? texts.rideStopped : texts.rideOffSale), Warning(reason)],
          ),
        if (draft)
          Panel(
            title: texts.tripDraft,
            children: [
              Text(texts.rideDraftHelp),
              if (ride.problem case final problem?) Warning(problemText(texts, problem.value)),
              FilledButton(onPressed: busy ? null : () => run(() => _trips.publishCarTrip(id: ride.id)), child: Text(texts.tripPublish)),
            ],
          ),
        if (ride.status == CarTripStatus.inProgress) OnTheRoad(ride.id),
        if (ride.status == CarTripStatus.inProgress || ride.bookedSeats > 0)
          OutlinedButton(onPressed: () => context.push('/share/trips/${ride.id}/safety'), child: Text(texts.safeTitle)),
        Panel(
          title: texts.tripDetailsTitle,
          children: [
            for (final stop in ride.stops) Line(format.place(stop.place), format.time(stop.at)),
            const Divider(height: 1),
            Fact(texts.rideCar, '${ride.vehicle}, ${ride.registrationNumber}'),
            Fact(texts.rideLuggage, luggageText(texts, ride.bags, ride.bagKg)),
            Fact(texts.rideDetour, '${ride.detourKm}'),
            Fact(texts.rideWishes, wishesText(texts, ride.wishes.map((wish) => wish.value))),
            Fact(texts.tripReference, ride.reference),
            if (weekly) OutlinedButton(onPressed: () => context.push('/share/weekly/${ride.planId}'), child: Text(texts.rideWeeklyOne)),
          ],
        ),
        if (!draft && ride.status != CarTripStatus.cancelled) RidePeople(ride),
        if (draft || onSale) ...[
          if (onSale) RidePlaces(ride),
          _seatsPanel(texts, ride),
          _pricePanel(texts, format, ride),
          Panel(
            title: texts.rideEdit,
            children: [
              if (!weekly) OutlinedButton(onPressed: busy ? null : _change, child: Text(draft ? texts.rideEdit : texts.tripUnpublish, textAlign: TextAlign.center)),
              OutlinedButton(
                onPressed: busy ? null : () => _cancel(
                        ride.bookedSeats > 0
                            ? texts.tripCancelRefund('${ride.bookedSeats}')
                            : weekly
                            ? texts.rideSkipSure
                            : texts.tripCancelSure,
                      ),
                child: Text(weekly ? texts.rideSkip : texts.tripCancel),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _seatsPanel(Texts texts, CarTrip ride) {
    final least = max(1, ride.bookedSeats + ride.heldSeats);
    final seats = whole(_seats.text, least, ride.mostSeats);
    return Panel(
      title: texts.rideSeats,
      children: [
        Entry(
          _seats,
          label: texts.rideUpTo('${ride.mostSeats}'),
          maxLength: 2,
          keyboard: TextInputType.number,
          onChanged: () => setState(() {}),
          error: seats == null ? texts.errorRideNumber('$least', '${ride.mostSeats}') : null,
        ),
        OutlinedButton(
          onPressed: busy || seats == null || seats == ride.seats
              ? null
              : () => run(() => _trips.changeCarTripSeats(id: ride.id, body: CarSeatsInput(seats: seats))),
          child: Text(texts.rideSeatsSave),
        ),
      ],
    );
  }

  Widget _pricePanel(Texts texts, Format format, CarTrip ride) {
    final price = amount(_price.text);
    return Panel(
      title: '${texts.ridePrice}: ${format.money(ride.seatPrice)}',
      children: [
        Entry(
          _price,
          label: texts.tripSeatPrice,
          maxLength: 12,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          onChanged: () => setState(() {}),
          error: price == null ? texts.errorAmount : null,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _negotiable,
          onChanged: (on) => setState(() => _negotiable = on!),
          title: Text(texts.rideNegotiable),
        ),
        Note(texts.ridePriceHelp),
        OutlinedButton(
          onPressed: busy || price == null || (price == ride.seatPrice && _negotiable == ride.negotiable)
              ? null
              : () => run(() => _trips.changeCarTripPrice(id: ride.id, body: CarSeatPriceInput(seatPrice: price, negotiable: _negotiable))),
          child: Text(texts.ridePriceSave),
        ),
      ],
    );
  }
}
