import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart' show catalogueProvider;
import '../seats/parts.dart' show Counter;
import '../seats/results_screen.dart' show journeyName;
import '../seats/search.dart';
import 'booking_screens.dart';
import 'data.dart';
import 'parts.dart';
import 'photos.dart';
import 'review_screens.dart' show RatingLine;
import 'words.dart';

/// Until Car Sharing is open, nobody can search or book here. Owners can register.
class CarSharingClosed extends StatelessWidget {
  const CarSharingClosed({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(
      children: [
        Heading(texts.rideClosedTitle),
        Text(texts.rideClosedHelp),
        OutlinedButton(onPressed: () => context.push('/share'), child: Text(texts.shareCar)),
      ],
    );
  }
}

bool _isClosed(AsyncValue<Object?> value) => value.error != null && errorCode(value.error!) == 'CAR_SHARING_CLOSED';

RouteLines _route(CarTripStop on, CarTripStop off) => RouteLines(from: on.place, leaves: on.at, to: off.place, arrives: off.at);

class CarsScreen extends ConsumerStatefulWidget {
  const CarsScreen(this.search, {super.key});

  final Search search;

  @override
  ConsumerState<CarsScreen> createState() => _CarsScreenState();
}

class _CarsScreenState extends ConsumerState<CarsScreen> {
  bool _ac = false;
  bool _negotiable = false;
  bool _noSmoking = false;
  int _bags = 0;
  PlaceName? _via;
  late DateTime _day = widget.search.day;

  bool _fits(CarOffer offer) =>
      (!_ac || offer.airConditioned) &&
      (!_negotiable || offer.negotiable) &&
      (!_noSmoking || offer.wishes.contains(CarOfferWishesItem.noSmoking)) &&
      (_bags == 0 || (offer.largeBags ?? 0) >= _bags);

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final search = Search(from: widget.search.from, to: widget.search.to, day: _day, people: widget.search.people);
    final provider = carOffersProvider((search: search, via: _via?.id));
    final offers = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(journeyName(context, ref, search) ?? texts.goCar, overflow: TextOverflow.ellipsis),
            Text(
              '${Format.of(context).day(search.day)} · ${texts.goPassengers}: ${search.people}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _isClosed(offers)
            ? const SingleChildScrollView(padding: EdgeInsets.all(16), child: CarSharingClosed())
            : Loaded(
                offers,
                retry: () => ref.invalidate(provider),
                explain: rideErrorText,
                builder: (offers) => RefreshIndicator(onRefresh: () => ref.refresh(provider.future), child: _list(texts, search, offers)),
              ),
      ),
    );
  }

  Future<void> _chooseVia(String title) async {
    final place = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(title)));
    if (place != null && mounted) setState(() => _via = place);
  }

  Widget _list(Texts texts, Search search, List<CarOffer> offers) {
    final shown = offers.where(_fits).toList();
    Widget chip(String label, bool on, ValueChanged<bool> change) =>
        FilterChip(label: Text(label), selected: on, onSelected: (on) => setState(() => change(on)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Days(
          ref.watch(carDaysProvider((from: search.from, to: search.to, via: _via?.id, people: search.people))).value ?? const [],
          chosen: Format.isoDay(search.day),
          onChoose: (day) => setState(() => _day = DateTime.parse(day)),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InputChip(
            avatar: const Icon(Icons.add_location_alt_outlined),
            label: Text(_via == null ? texts.rideVia : Format.of(context).place(_via!)),
            onPressed: () => _chooseVia(texts.rideVia),
            onDeleted: _via == null ? null : () => setState(() => _via = null),
            deleteButtonTooltipMessage: texts.rideViaRemove,
          ),
        ),
        if (offers.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              chip(texts.findAc, _ac, (on) => _ac = on),
              chip(texts.rideOffers, _negotiable, (on) => _negotiable = on),
              chip(texts.rideNoSmoking, _noSmoking, (on) => _noSmoking = on),
            ],
          ),
        if (offers.isNotEmpty) Counter(Icons.luggage_outlined, texts.rideBagsNeeded, _bags, 0, 9, (bags) => setState(() => _bags = bags)),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: shown.isEmpty
              ? Heading(offers.isEmpty ? texts.rideNoneFound : texts.rideNoneFiltered)
              : Note(texts.rideCount('${search.people}', '${shown.length}')),
        ),
        const SizedBox(height: 12),
        if (offers.isEmpty) Text(texts.rideNoneHelp),
        for (final offer in shown) Padding(padding: const EdgeInsets.only(bottom: 12), child: _OfferCard(offer, search)),
      ],
    );
  }
}

/// Other days may be cheaper.
class _Days extends StatelessWidget {
  const _Days(this.days, {required this.chosen, required this.onChoose});

  final List<CarTripDay> days;
  final String chosen;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    if (days.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        spacing: 8,
        children: [
          for (final day in days)
            Semantics(
              selected: day.date == chosen,
              child: Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: day.date == chosen ? AppColors.blue : AppColors.line, width: day.date == chosen ? 2 : 1),
                ),
                child: InkWell(
                  onTap: () => onChoose(day.date),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(format.day(DateTime.parse(day.date)), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Note(texts.rideDayCars('${day.cars}')),
                        Text(texts.rideDayFrom(format.money(day.lowestPrice))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard(this.offer, this.search);

  final CarOffer offer;
  final Search search;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(address('/cars/${offer.id}', {...search.query, 'on': offer.pickup.id, 'off': offer.dropoff.id})),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(carName(offer), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Pill(texts.findVerified, AppColors.greenText),
                ],
              ),
              _route(offer.pickup, offer.dropoff),
              Text(
                [offer.airConditioned ? texts.findAc : texts.findNoAc, ...offer.wishes.map((wish) => wishText(texts, wish.value))].join(' · '),
              ),
              const Divider(height: 1),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texts.rideSeatsLeft('${offer.freeSeats}', '${offer.seats}'),
                        style: const TextStyle(color: AppColors.greenText, fontWeight: FontWeight.w600),
                      ),
                      Note(offer.owner),
                      RatingLine(offer.rating),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Format.of(context).money(offer.seatPrice), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      Note(texts.findPerSeat),
                    ],
                  ),
                ],
              ),
              if (offer.negotiable) Align(alignment: AlignmentDirectional.centerStart, child: Pill(texts.rideOffers, AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class CarOfferScreen extends ConsumerWidget {
  const CarOfferScreen(this.id, this.query, {super.key});

  final String id;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(carOfferProvider(id));
    final offer = query['offer'] == null ? null : ref.watch(priceOfferProvider((id: query['offer']!, owner: false))).value;
    final agreed = offer != null && offer.tripId == id && isAgreed(offer) ? offer : null;
    return StepScaffold(
      title: Texts.of(context).tripDetailsTitle,
      children: [
        if (_isClosed(detail))
          const CarSharingClosed()
        else
          Loaded(
            detail,
            retry: () => ref.invalidate(carOfferProvider(id)),
            explain: rideErrorText,
            builder: (detail) => _details(context, detail, agreed, ref.watch(catalogueProvider).value?.comforts ?? const []),
          ),
      ],
    );
  }

  Widget _details(BuildContext context, CarOfferDetail detail, CarPriceOffer? agreed, List<VehicleFeature> catalogue) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final CarOfferDetail(:offer, :stops) = detail;
    CarTripStop stop(String? id, CarTripStop other) => stops.where((stop) => stop.id == id).firstOrNull ?? other;
    final between = stops.sublist(1, stops.length - 1).map((stop) => '${format.place(stop.place)}, ${format.time(stop.at)}');
    final gears = switch (offer.transmission) {
      'AUTOMATIC' => texts.shareAutomatic,
      'MANUAL' => texts.shareManual,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        CarPhotos(offer.id, carName(offer)),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [Heading(carName(offer)), Pill(texts.findVerified, AppColors.greenText)],
        ),
        Panel(
          children: [
            _route(stop(query['on'], offer.pickup), stop(query['off'], offer.dropoff)),
            Fact(texts.rideStops, between.isEmpty ? texts.ownNone : between.join('; ')),
            Fact(texts.tripSeats, texts.rideSeatsLeft('${offer.freeSeats}', '${offer.seats}')),
            Fact(texts.rideLuggage, luggageText(texts, offer.bags, offer.bagKg)),
            Fact(texts.rideOwnerWishes, wishesText(texts, offer.wishes.map((wish) => wish.value))),
            if (detail.detourKm > 0)
              TextButton(
                onPressed: () => context.push(address('/cars/${offer.id}/place', query)),
                child: Text(texts.askPlaceLink, textAlign: TextAlign.center),
              ),
          ],
        ),
        Panel(
          title: texts.findPrice,
          children: [
            Text(format.money(agreed?.seatPrice ?? offer.seatPrice), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
            if (agreed != null)
              Align(alignment: AlignmentDirectional.centerStart, child: Pill(texts.offerAgreed, AppColors.greenText))
            else if (offer.negotiable)
              Align(alignment: AlignmentDirectional.centerStart, child: Pill(texts.rideOffers, AppColors.muted)),
          ],
        ),
        SeatPicker(detail, query, agreed: agreed),
        Panel(
          title: texts.rideInCar,
          children: [
            Line(texts.findAc, offer.airConditioned ? texts.yes : texts.no),
            if (gears != null) Line(texts.shareGears, gears),
            if (offer.largeBags case final bags?) Line(texts.ownLuggage, '$bags'),
            for (final feature in catalogue)
              if (detail.features.where((one) => one.id == feature.id).firstOrNull case final has?)
                Line(format.own(feature.name, feature.nameTa, feature.nameSi), has.value == 'true' ? texts.yes : has.value),
          ],
        ),
        Panel(
          title: texts.shareCarOwner,
          children: [
            Row(
              spacing: 12,
              children: [
                OwnerFace.ofTrip(offer.id, offer.owner),
                Expanded(child: Text(offer.owner, style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
            RatingLine(offer.rating),
            Note(texts.rideSince(MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(detail.ownerSince)))),
            Fact(texts.rideCheckedByUs, texts.rideCheckedList),
            OutlinedButton(onPressed: () => context.push('/cars/${offer.id}/owner'), child: Text(texts.profileSee, textAlign: TextAlign.center)),
          ],
        ),
        Text(texts.ridePrivate),
      ],
    );
  }
}
