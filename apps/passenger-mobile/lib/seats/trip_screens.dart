import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart' show Loaded, Panel;
import 'data.dart';
import 'parts.dart';
import 'results_screen.dart';
import 'search.dart';
import 'seat_map.dart';

/// Shows a trip once it is loaded.
class TripLoader extends ConsumerWidget {
  const TripLoader(this.id, this.builder, {super.key, this.van = false});

  final String id;
  final Widget Function(TripOfferDetail trip) builder;

  /// Whether a whole van is booked here and not single seats.
  final bool van;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(offerProvider(id));
    if (trip.value case final trip?) {
      if ((van ? trip.offer.wholeVehiclePrice : trip.offer.seatPrice) != null) return builder(trip);
      return StepScaffold(
        title: Texts.of(context).tripDetailsTitle,
        children: [Text(van ? Texts.of(context).errorVanGone : Texts.of(context).errorTripGone)],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).tripDetailsTitle)),
      body: Center(child: Loaded(trip, retry: () => ref.invalidate(offerProvider(id)), builder: builder)),
    );
  }
}

/// The stop with this id, or else the one near the place that was searched for.
TripStop chosenStop(TripOfferDetail trip, TripStopKind kind, String? id) =>
    trip.stops.where((stop) => stop.kind == kind && stop.id == id).firstOrNull ??
    (kind == TripStopKind.pickup ? trip.offer.pickup : trip.offer.dropoff);

List<Widget> vanHeader(Texts texts, TripOffer offer) => [
  const ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.all(Radius.circular(16))),
      child: SizedBox(height: 120, child: Icon(Icons.airport_shuttle, size: 88, color: Colors.white)),
    ),
  ),
  Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [Heading(offer.vehicle), Pill(texts.findVerified, AppColors.greenText)],
  ),
  Text(offer.company, style: const TextStyle(color: AppColors.muted)),
];

List<Widget> vanFacts(Texts texts, TripOfferDetail trip) => [
  Heading(texts.tripInVan),
  for (final (icon, text) in [
    (Icons.ac_unit, trip.offer.airConditioned ? texts.findAc : texts.findNoAc),
    (Icons.airline_seat_recline_normal, texts.tripSeatCount('${trip.offer.seats}')),
    if (trip.offer.luggagePieces case final bags?) (Icons.luggage_outlined, texts.findBags('$bags')),
  ])
    Row(spacing: 12, children: [Icon(icon, size: 20, color: AppColors.muted), Expanded(child: Text(text))]),
  if (trip.description case final description?) Text(description),
];

class TripScreen extends StatelessWidget {
  const TripScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final offer = trip.offer;
    final untouched = trip.seats.every((seat) => seat.state != TripSeatState.booked && seat.state != TripSeatState.held);
    return StepScaffold(
      title: texts.tripDetailsTitle,
      footer: [
        Line(texts.payEachSeat, Format.of(context).money(offer.seatPrice ?? 0), big: true),
        FilledButton(
          onPressed: offer.freeSeats == 0 ? null : () => context.push(address('/trips/${offer.id}/seats', query)),
          child: Text(texts.seatChooseButton),
        ),
      ],
      children: [
        ...vanHeader(texts, offer),
        Panel(
          children: [
            RouteLines.stops(chosenStop(trip, TripStopKind.pickup, query['on']), chosenStop(trip, TripStopKind.dropoff, query['off'])),
          ],
        ),
        Panel(
          title: texts.findSeatsLeft('${offer.freeSeats}'),
          children: [if (untouched && offer.wholeVehiclePrice != null) Text(texts.seatFirstNote, style: const TextStyle(color: AppColors.muted))],
        ),
        ...vanFacts(texts, trip),
        Panel(title: texts.tripCancelling, children: [CancelTerms(offer.freeCancellationHours, offer.lateRefundPercent)]),
      ],
    );
  }
}

class SeatsScreen extends ConsumerStatefulWidget {
  const SeatsScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  ConsumerState<SeatsScreen> createState() => _SeatsScreenState();
}

class _SeatsScreenState extends ConsumerState<SeatsScreen> {
  List<int> _chosen = [];

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final TripOfferDetail(:offer, :seats) = widget.trip;
    final search = Search.read(widget.query);
    // Somebody else may have taken a chosen seat meanwhile.
    final kept = [
      for (final number in _chosen)
        if (seats.any((seat) => seat.seatNo == number && seat.state == TripSeatState.available)) number,
    ];
    final mine = seats.where((seat) => kept.contains(seat.seatNo)).toList();
    final ready = mine.length == search.people;
    final names = mine.map((seat) => seat.label).join(', ');
    return StepScaffold(
      title: texts.seatChoose('${search.people}'),
      subtitle: journeyName(context, ref, search),
      footer: [
        Line(
          mine.isEmpty ? texts.seatNoneChosen : mine.length == 1 ? texts.seatOne(names) : texts.seatMany(names),
          format.money((offer.seatPrice ?? 0) * mine.length),
          big: true,
        ),
        FilledButton(
          onPressed: ready
              ? () => context.push(address('/trips/${offer.id}/stops', {...widget.query, 'seats': mine.map((seat) => seat.seatNo).join(',')}))
              : null,
          child: Text(ready ? texts.goOn : texts.seatChoose('${search.people}')),
        ),
      ],
      children: [
        SeatMap(seats: seats, chosen: kept, onPick: (seat) => setState(() => _chosen = pick(kept, seat, search.people))),
        if (seats.any((seat) => seat.state == TripSeatState.held)) _note(texts.seatHoldNote),
        if (seats.any((seat) => seat.ladies)) _note(texts.seatWomenNote),
      ],
    );
  }

  Widget _note(String text) => Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted));
}

class StopsScreen extends ConsumerStatefulWidget {
  const StopsScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  ConsumerState<StopsScreen> createState() => _StopsScreenState();
}

class _StopsScreenState extends ConsumerState<StopsScreen> {
  late String _on = chosenStop(widget.trip, TripStopKind.pickup, widget.query['on']).id;
  late String _off = chosenStop(widget.trip, TripStopKind.dropoff, widget.query['off']).id;

  Future<void> _next() async {
    final path = address('/trips/${widget.trip.offer.id}/people', {...widget.query, 'on': _on, 'off': _off});
    if (await isLoggedIn(context, ref) && mounted) await context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    Widget tile(TripStop stop, String chosen, void Function(String id) save) => ChoiceTile(
      title: format.place(stop.place),
      detail: format.dayTime(stop.at),
      chosen: stop.id == chosen,
      onTap: () => setState(() => save(stop.id)),
    );
    return StepScaffold(
      title: texts.stopsTitle,
      subtitle: journeyName(context, ref, Search.read(widget.query)),
      footer: [FilledButton(onPressed: _next, child: Text(texts.goOn))],
      children: [
        Heading(texts.stopsPickup),
        for (final stop in widget.trip.stops)
          if (stop.kind == TripStopKind.pickup) tile(stop, _on, (id) => _on = id),
        Heading(texts.stopsDropoff),
        for (final stop in widget.trip.stops)
          if (stop.kind == TripStopKind.dropoff) tile(stop, _off, (id) => _off = id),
      ],
    );
  }
}
