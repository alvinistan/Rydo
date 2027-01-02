import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/parts.dart' show ChoiceTile;
import '../share/parts.dart';
import 'data.dart';
import 'draft.dart';
import 'parts.dart';
import 'words.dart';

/// Writes a trip, or changes a draft or a weekly trip. Whatever stops it from going on sale is shown on its own screen afterwards.
class RideFormScreen extends ConsumerStatefulWidget {
  const RideFormScreen({super.key, this.ride, this.plan});

  final CarTrip? ride;
  final CarTripPlan? plan;

  @override
  ConsumerState<RideFormScreen> createState() => _RideFormScreenState();
}

class _RideFormScreenState extends ConsumerState<RideFormScreen> with Saving {
  late final CarTrip? _ride = widget.ride;
  late final CarTripPlan? _plan = widget.plan;
  late final _draft = _ride != null
      ? RideDraft.ride(_ride)
      : _plan != null
      ? RideDraft.plan(_plan)
      : RideDraft();
  late final _seats = TextEditingController(text: '${_ride?.seats ?? _plan?.journey.seats ?? ''}');
  late final _detour = TextEditingController(text: '${_ride?.detourKm ?? _plan?.journey.detourKm ?? 5}');
  late final _bags = TextEditingController(text: '${_new ? 1 : _ride?.bags ?? _plan?.journey.bags ?? 0}');
  late final _bagKg = TextEditingController(text: '${_new ? 20 : _ride?.bagKg ?? _plan?.journey.bagKg ?? ''}');
  late final _price = TextEditingController(text: '${_ride?.seatPrice ?? _plan?.journey.seatPrice ?? ''}');
  bool _checked = false;

  bool get _new => _ride == null && _plan == null;
  bool get _weekly => _draft.often == Often.weekly;

  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  @override
  void dispose() {
    for (final field in [_seats, _detour, _bags, _bagKg, _price]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save(CarJourney? journey, Times? times, {required bool publish}) async {
    setState(() => _checked = true);
    if (journey == null || times == null || !_draft.timed) return;
    final trips = ref.read(apiProvider).carSharingTrips;
    var path = '/share/trips';
    final done = await run(() async {
      if (_weekly) {
        final body = CarTripPlanInput(
          journey: journey,
          weekdays: _draft.weekdays.toList()..sort(),
          leaves: RideDraft.clockText(_draft.leaves!),
          startsOn: Format.isoDay(_draft.day!),
          endsOn: _draft.until == null ? null : Format.isoDay(_draft.until!),
        );
        final plan = await (_plan == null ? trips.createCarTripPlan(body: body) : trips.updateCarTripPlan(id: _plan.id, body: body));
        path = '/share/weekly/${plan.id}';
        return;
      }
      final saved = _ride == null
          ? await trips.createCarTrip(body: NewCarTrip(journey: journey, departsAt: times.departs, returnsAt: _draft.returnsAt))
          : [await trips.updateCarTrip(id: _ride.id, body: CarTripInput(journey: journey, departsAt: times.departs))];
      if (saved.length == 1) path = '/share/trips/${saved.single.id}';
      if (!publish) return;
      for (final ride in saved) {
        try {
          await trips.publishCarTrip(id: ride.id);
        } on Exception {
          // A trip that cannot go on sale is still saved, and its screen says why.
        }
      }
    });
    if (!done || !mounted) return;
    if (!_new) return Navigator.of(context).pop();
    // Back leads to the list and not to the form, which would make the trip again.
    path == '/share/trips' && context.canPop() ? context.pop() : context.pushReplacement(path);
  }

  Future<void> _place(String title, void Function(PlaceName place) save) async {
    final place = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(title)));
    if (place != null && mounted) setState(() => save(place));
  }

  Future<void> _day(DateTime? now, DateTime first, void Function(DateTime day) save) async {
    final day = await showDatePicker(
      context: context,
      initialDate: now == null || now.isBefore(first) ? first : now,
      firstDate: first,
      lastDate: first.add(const Duration(days: 365)),
    );
    if (day != null && mounted) setState(() => save(day));
  }

  Future<void> _time(TimeOfDay? now, void Function(TimeOfDay time) save) async {
    final time = await showTimePicker(context: context, initialTime: now ?? const TimeOfDay(hour: 7, minute: 0));
    if (time != null && mounted) setState(() => save(time));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final from = _draft.from;
    final to = _draft.to;
    final road = from == null || to == null || _draft.samePlace ? null : ref.watch(roadProvider((from: from.id, to: to.id))).value;
    final times = _draft.times(road?.minutes);
    final loading = times == null ? null : ref.watch(choicesProvider(times));
    final choices = loading?.value;
    final car = choices?.cars.where((car) => car.id == _draft.vehicleId).firstOrNull;
    final mostSeats = car?.mostSeats ?? 60;
    final mostDetour = choices?.mostDetourKm ?? 1000;
    final seats = whole(_seats.text, 1, mostSeats);
    final price = amount(_price.text);
    final kgFine = _bagKg.text.trim().isEmpty || whole(_bagKg.text, 1, 100) != null;
    final journey = !kgFine
        ? null
        : _draft.journey(
            times,
            seats: seats,
            price: price,
            detour: whole(_detour.text, 0, mostDetour),
            bags: whole(_bags.text, 0, 20),
            bagKg: whole(_bagKg.text, 1, 100),
          );
    return ShareScaffold(
      title: _new ? texts.rideNew : texts.rideEdit,
      children: [
        _where(texts, road, times),
        Panel(
          title: texts.rideCar,
          children: [
            if (loading == null)
              Note(texts.tripTimesFirst)
            else
              Loaded(loading, retry: () => ref.invalidate(choicesProvider(times!)), explain: rideErrorText, builder: (choices) => _cars(texts, choices)),
            _number(texts, _seats, texts.rideSeats, 1, mostSeats),
            _number(texts, _detour, texts.rideDetour, 0, mostDetour),
            _number(texts, _bags, texts.rideBags, 0, 20),
            _number(texts, _bagKg, texts.rideBagKg, 1, 100, needed: false),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(texts.rideWishes, style: const TextStyle(fontWeight: FontWeight.w600)),
                for (final wish in wishList)
                  _tick(wishText(texts, wish.value), _draft.wishes.contains(wish), (on) => on ? _draft.wishes.add(wish) : _draft.wishes.remove(wish)),
              ],
            ),
          ],
        ),
        Panel(
          title: texts.ridePrice,
          children: [
            Entry(
              _price,
              label: texts.tripSeatPrice,
              maxLength: 12,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: () => setState(() {}),
              error: _priceError(texts, price, choices),
              enabled: !(_ride?.priceFixed ?? false),
            ),
            Note(_ride?.priceFixed ?? false ? texts.ridePriceFixed : texts.ridePriceHelp),
            if (_plan != null) Note(texts.ridePricePlan),
            if (choices != null && price != null && seats != null)
              ..._money(texts, earnings(price, seats, choices.commissionPercent), choices.commissionPercent),
          ],
        ),
        if (_plan != null) Note(texts.serviceChangeNote),
        if (_checked && (journey == null || !_draft.timed)) Problem(texts.errorTripIncomplete),
        FilledButton(
          onPressed: busy ? null : () => _save(journey, times, publish: true),
          child: Text(_plan == null ? texts.tripPublish : texts.serviceSave),
        ),
        if (!_weekly) OutlinedButton(onPressed: busy ? null : () => _save(journey, times, publish: false), child: Text(texts.tripSave)),
      ],
    );
  }

  Widget _where(Texts texts, RoadTravel? road, Times? times) {
    final format = Format.of(context);
    final today = Format.today();
    final draft = _draft;
    String? place(PlaceName? place) => place == null ? null : format.place(place);
    String? day(DateTime? day) => day == null ? null : format.day(day);
    String? missing(Object? value) => _checked && value == null ? texts.errorNeeded : null;
    return Panel(
      title: texts.tripWhere,
      children: [
        PickField(
          label: texts.tripFrom,
          value: place(draft.from),
          icon: Icons.trip_origin,
          error: missing(draft.from),
          onTap: () => _place(texts.tripFrom, (place) => draft
            ..from = place
            ..arrives = null),
        ),
        PickField(
          label: texts.tripTo,
          value: place(draft.to),
          icon: Icons.location_on_outlined,
          error: draft.samePlace ? texts.errorTripSamePlace : missing(draft.to),
          onTap: () => _place(texts.tripTo, (place) => draft
            ..to = place
            ..arrives = null),
        ),
        if (_new)
          for (final (often, title, help) in [
            (Often.once, texts.rideOnce, texts.rideOnceHelp),
            (Often.back, texts.rideReturn, texts.rideReturnHelp),
            (Often.weekly, texts.rideWeek, texts.rideWeekHelp),
          ])
            ChoiceTile(title: title, detail: help, chosen: draft.often == often, onTap: () => setState(() => draft.often = often)),
        if (_weekly) _weekdays(texts),
        PickField(
          label: _weekly ? texts.serviceFirstDay : texts.tripDate,
          value: day(draft.day),
          icon: Icons.calendar_today_outlined,
          error: missing(draft.day),
          // A weekly trip that runs already keeps its first day.
          onTap: () => _day(draft.day, _plan != null && draft.day!.isBefore(today) ? draft.day! : today, (day) => draft.day = day),
        ),
        if (_weekly)
          PickField(
            label: texts.serviceLastDay,
            value: day(draft.until),
            icon: Icons.calendar_today_outlined,
            onClear: () => setState(() => draft.until = null),
            onTap: () => _day(draft.until, draft.day ?? today, (day) => draft.until = day),
          ),
        PickField(
          label: texts.tripLeaves,
          value: _clock(draft.leaves),
          icon: Icons.schedule,
          error: missing(draft.leaves),
          onTap: () => _time(draft.leaves, (time) => draft.leaves = time),
        ),
        PickField(
          label: texts.tripArrives,
          value: _clock(draft.arrives),
          icon: Icons.schedule,
          error: draft.leaves != null && draft.day != null ? missing(times) : null,
          onClear: () => setState(() => draft.arrives = null),
          onTap: () => _time(draft.arrives ?? (times == null ? null : RideDraft.clock(times.arrives)), (time) => draft.arrives = time),
        ),
        if (draft.arrives == null && road != null && times != null)
          Note(texts.tripEstimate(_weekly ? format.time(times.arrives) : format.dayTime(times.arrives), '${road.distanceKm}')),
        if (draft.often == Often.back) ...[
          PickField(
            label: texts.rideBackDay,
            value: day(draft.backDay),
            icon: Icons.calendar_today_outlined,
            error: missing(draft.backDay),
            onTap: () => _day(draft.backDay, draft.day ?? today, (day) => draft.backDay = day),
          ),
          PickField(
            label: texts.rideBackLeaves,
            value: _clock(draft.backLeaves),
            icon: Icons.schedule,
            error: missing(draft.backLeaves),
            onTap: () => _time(draft.backLeaves, (time) => draft.backLeaves = time),
          ),
        ],
        for (final (index, stop) in draft.stops.indexed) _stop(texts, format, texts.rideStop('${index + 1}'), stop),
        OutlinedButton.icon(
          onPressed: draft.stops.length >= 20 ? null : () => setState(() => draft.stops.add(StopRow())),
          icon: const Icon(Icons.add),
          label: Text(texts.rideStopAdd),
        ),
      ],
    );
  }

  String? _clock(TimeOfDay? time) => time == null ? null : Format.of(context).time(Format.moment(Format.today(), time));

  Widget _stop(Texts texts, Format format, String name, StopRow stop) => Material(
    color: AppColors.canvas,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
              IconButton(
                tooltip: '${texts.ownRemove}: $name',
                onPressed: () => setState(() => _draft.stops.remove(stop)),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          PickField(
            label: texts.tripPlace,
            value: stop.place == null ? null : format.place(stop.place!),
            icon: Icons.location_on_outlined,
            error: _checked && stop.place == null ? texts.errorNeeded : null,
            onTap: () => _place(name, (place) => stop.place = place),
          ),
          PickField(
            label: texts.tripTime,
            value: _clock(stop.time),
            icon: Icons.schedule,
            error: _checked && stop.time == null ? texts.errorNeeded : null,
            onTap: () => _time(stop.time ?? _draft.leaves, (time) => stop.time = time),
          ),
          _tick(texts.rideStopOn, stop.pickup, (on) => stop.pickup = on),
          _tick(texts.rideStopOff, stop.dropoff, (on) => stop.dropoff = on),
          if (_checked && !stop.pickup && !stop.dropoff) Problem(texts.errorRideStops),
        ],
      ),
    ),
  );

  Widget _weekdays(Texts texts) {
    final chosen = _draft.weekdays;
    void only(List<int> days) => setState(() => chosen
      ..clear()
      ..addAll(days));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var day = 1; day <= 7; day++)
              FilterChip(
                label: Text(Format.of(context).weekday(day)),
                selected: chosen.contains(day),
                onSelected: (on) => setState(() => on ? chosen.add(day) : chosen.remove(day)),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ActionChip(label: Text(texts.rideMonFri), onPressed: () => only([1, 2, 3, 4, 5])),
            ActionChip(label: Text(texts.rideSatSun), onPressed: () => only([6, 7])),
          ],
        ),
        if (_checked && chosen.isEmpty) Problem(texts.errorServiceDays),
      ],
    );
  }

  Widget _cars(Texts texts, CarTripChoices choices) {
    if (choices.cars.isEmpty) return Note(texts.ownVehicleNone);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final car in choices.cars)
          ChoiceTile(
            title: '${car.title}, ${car.registrationNumber}',
            // Each day of a weekly trip has its own answer.
            detail: car.problem != null && !_weekly ? problemText(texts, car.problem!.value) : texts.rideUpTo('${car.mostSeats}'),
            chosen: _draft.vehicleId == car.id,
            onTap: () => setState(() {
              _draft.vehicleId = car.id;
              final seats = whole(_seats.text, 1, 60) ?? car.mostSeats;
              _seats.text = '${seats > car.mostSeats ? car.mostSeats : seats}';
            }),
          ),
        if (_checked && _draft.vehicleId == null) Problem(texts.errorRideCarNone),
      ],
    );
  }

  Widget _number(Texts texts, TextEditingController field, String label, int from, int to, {bool needed = true}) => Entry(
    field,
    label: label,
    maxLength: 4,
    keyboard: TextInputType.number,
    onChanged: () => setState(() {}),
    error: _checked && (needed || field.text.trim().isNotEmpty) && whole(field.text, from, to) == null ? texts.errorRideNumber('$from', '$to') : null,
  );

  Widget _tick(String label, bool on, void Function(bool on) change) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    value: on,
    onChanged: (on) => setState(() => change(on!)),
    title: Text(label),
  );

  String? _priceError(Texts texts, num? price, CarTripChoices? choices) {
    if (price == null) return _checked ? texts.errorAmount : null;
    if (choices?.lowestPrice case final lowest? when price < lowest) return texts.errorRideLow;
    if (choices?.highestPrice case final highest? when price > highest) return texts.errorRideHigh;
    return null;
  }

  List<Widget> _money(Texts texts, ({num sum, num commission, num rest}) money, num percent) {
    final format = Format.of(context);
    return [
      Line(texts.tripIfAll, format.money(money.sum)),
      Line(texts.tripCommission('$percent'), format.money(money.commission)),
      Line(texts.tripYouGet, format.money(money.rest), big: true),
    ];
  }
}
