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
import 'seat_buttons.dart';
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
  }

  @override
  void dispose() {
    _seats.dispose();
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
            Fact(texts.ridePrice, format.money(ride.seatPrice)),
            Fact(texts.tripReference, ride.reference),
            if (weekly) OutlinedButton(onPressed: () => context.push('/share/weekly/${ride.planId}'), child: Text(texts.rideWeeklyOne)),
          ],
        ),
        if (!draft && ride.status != CarTripStatus.cancelled) RidePeople(ride),
        if (draft || onSale) ...[
          if (onSale) RidePlaces(ride),
          _seatsPanel(texts, ride),
          _ladiesPanel(texts, ride),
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

  /// Which seats only women may book. Each tap is saved at once.
  Widget _ladiesPanel(Texts texts, CarTrip ride) => Panel(
    title: texts.rideLadies,
    children: [
      Note(texts.rideLadiesHelp),
      Loaded(
        ref.watch(rideSeatsProvider(ride.id)),
        retry: () => ref.invalidate(rideSeatsProvider(ride.id)),
        explain: rideErrorText,
        builder: (seats) => SeatButtons(
          seats,
          onPick: busy
              ? null
              : (picked) => run(
                  () => _trips.keepCarSeatsForWomen(
                    id: ride.id,
                    body: CarLadiesSeatsInput(
                      seatNos: {
                        for (final seat in seats)
                          if (seat == picked ? !seat.ladies : seat.ladies) seat.seatNo,
                      }.toList(),
                    ),
                  ),
                ),
        ),
      ),
    ],
  );
}
