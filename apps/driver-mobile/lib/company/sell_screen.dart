import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../cash.dart' show amountOf;
import '../trips.dart';
import 'data.dart';

/// Writes a trip and puts it on sale. The server checks everything again.
class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> with Saving {
  PlaceName? _from;
  PlaceName? _to;
  DateTime? _day;
  TimeOfDay? _leaves;

  /// Null while the estimate of the road is used.
  TimeOfDay? _arrives;
  var _mode = TripInputMode.flexible;
  final _seat = TextEditingController();
  final _van = TextEditingController();
  bool _transfers = true;
  String? _vehicleId;
  String? _driverId;
  bool _checked = false;

  /// Numbers of the seats that are not for sale on this trip. Null: as in the van.
  Set<String>? _closed;

  /// A trip that was saved but could not go on sale is changed the next time, not written twice.
  String? _savedId;

  @override
  get changes => fewSeatsProvider;

  @override
  String explain(Texts texts, Object error) =>
      [companyError(texts, error), if (_savedId != null) texts.tripSavedOnly].join(' ');

  bool get _samePlace => _from != null && _from!.id == _to?.id;
  num? get _seatPrice => _mode == TripInputMode.privateOnly ? null : _positive(_seat);
  num? get _vanPrice => _mode == TripInputMode.seatOnly ? null : _positive(_van);
  bool get _pricesFine => (_mode == TripInputMode.privateOnly || _seatPrice != null) && (_mode == TripInputMode.seatOnly || _vanPrice != null);

  static num? _positive(TextEditingController field) => switch (amountOf(field.text)) {
    final amount? when amount > 0 => amount,
    _ => null,
  };

  @override
  void dispose() {
    _seat.dispose();
    _van.dispose();
    super.dispose();
  }

  (DateTime, DateTime)? _times(int? minutes) {
    final (day, leaves, arrives) = (_day, _leaves, _arrives);
    if (day == null || leaves == null) return null;
    final departs = Format.moment(day, leaves);
    if (arrives == null) return minutes == null ? null : (departs, departs.add(Duration(minutes: minutes)));
    final sameDay = Format.moment(day, arrives);
    // An arrival before the departure on the clock is on the next day.
    return (departs, sameDay.isAfter(departs) ? sameDay : sameDay.add(const Duration(days: 1)));
  }

  Future<void> _choosePlace(String title, void Function(PlaceName place) save) async {
    final place = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(title)));
    if (place == null || !mounted) return;
    setState(() {
      save(place);
      _arrives = null;
    });
  }

  Future<void> _chooseDay() async {
    final today = Format.today();
    final day = await showDatePicker(context: context, initialDate: _day ?? today, firstDate: today, lastDate: today.add(const Duration(days: 180)));
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _chooseTime(TimeOfDay? now, void Function(TimeOfDay time) save) async {
    final time = await showTimePicker(context: context, initialTime: now ?? const TimeOfDay(hour: 8, minute: 0));
    if (time != null && mounted) setState(() => save(time));
  }

  Future<void> _sell((DateTime, DateTime)? times, TripVanChoice? van, TripDriverChoice? driver) async {
    setState(() => _checked = true);
    final (from, to) = (_from, _to);
    if (from == null || to == null || _samePlace || times == null || !_pricesFine || van == null || van.problem != null || driver == null) return;
    final plan = _plan(van);
    if (plan.every((seat) => seat.state == TripSeatState.blocked)) return;
    final trips = ref.read(apiProvider).trips;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final texts = Texts.of(context);
    final body = TripInput(
      fromId: from.id,
      toId: to.id,
      departsAt: times.$1,
      arrivesAt: times.$2,
      stops: const [],
      vehicleId: van.id,
      mode: _mode,
      seatPrice: _seatPrice,
      wholeVehiclePrice: _vanPrice,
      acceptsTransfers: _transfers,
      closedSeats: _closed == null ? null : [for (final seat in plan) if (seat.state == TripSeatState.blocked) seat.label],
    );
    final sold = await run(() async {
      final trip = await (_savedId == null ? trips.createTrip(body: body) : trips.updateTrip(id: _savedId!, body: body));
      _savedId = trip.id;
      await trips.publishTrip(id: trip.id, body: TripDriverInput(driverId: driver.id));
    });
    container.invalidate(driverTripsProvider);
    if (!sold || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(texts.companyOnSale)));
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final (from, to) = (_from, _to);
    final road = from == null || to == null || _samePlace ? null : ref.watch(roadProvider((from.id, to.id))).value;
    final times = _times(road?.minutes);
    final vans = times == null ? null : ref.watch(vansForTripProvider(times));
    final van = vans?.value?.where((van) => van.id == _vehicleId).firstOrNull;
    final free = [...?van?.drivers.where((driver) => driver.problem == null)];
    final driver = free.where((driver) => driver.id == _driverId).firstOrNull ?? free.where((driver) => driver.role != null).firstOrNull;
    String place(PlaceName? place) => place == null ? texts.placeFind : format.place(place);
    void changed() => setState(() {});
    return StepScaffold(
      title: texts.companySell,
      footer: [FilledButton(onPressed: busy ? null : () => _sell(times, van, driver), child: Text(texts.companyPutOnSale))],
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _row(Icons.trip_origin, texts.tripFrom, place(from), () => _choosePlace(texts.tripFrom, (place) => _from = place)),
              const Divider(height: 1),
              _row(Icons.location_on_outlined, texts.tripTo, place(to), () => _choosePlace(texts.tripTo, (place) => _to = place)),
              const Divider(height: 1),
              _row(Icons.calendar_today_outlined, texts.tripDate, _day == null ? texts.ownChoose : format.day(_day!), _chooseDay),
              const Divider(height: 1),
              _row(Icons.schedule, texts.tripLeaves, _leaves?.format(context) ?? texts.ownChoose, () => _chooseTime(_leaves, (time) => _leaves = time)),
              const Divider(height: 1),
              _row(
                Icons.flag_outlined,
                texts.tripArrives,
                times == null ? texts.ownChoose : format.dayTime(times.$2),
                () => _chooseTime(_arrives ?? (times == null ? null : TimeOfDay.fromDateTime(Format.there(times.$2))), (time) => _arrives = time),
              ),
            ],
          ),
        ),
        if (_arrives == null && road != null && times != null)
          Text(texts.tripEstimate(format.dayTime(times.$2), '${road.distanceKm}'), style: const TextStyle(color: AppColors.muted)),
        if (_samePlace) _problem(texts.errorTripSamePlace),
        if (_checked && !_samePlace && (from == null || to == null || times == null)) _problem(texts.errorTripIncomplete),
        Heading(texts.tripSell),
        RadioGroup<TripInputMode>(
          groupValue: _mode,
          onChanged: (mode) => setState(() => _mode = mode!),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (mode, name, help) in [
                  (TripInputMode.flexible, texts.tripBoth, texts.tripBothHelp),
                  (TripInputMode.seatOnly, texts.tripSeatsOnly, texts.tripSeatsOnlyHelp),
                  (TripInputMode.privateOnly, texts.tripFullVanOnly, texts.tripFullVanHelp),
                ])
                  RadioListTile<TripInputMode>(value: mode, title: Text(name), subtitle: Text(help)),
              ],
            ),
          ),
        ),
        if (_mode != TripInputMode.privateOnly) _price(_seat, texts.tripSeatPrice, changed, _seatPrice, texts),
        if (_mode != TripInputMode.seatOnly) _price(_van, texts.tripVanPrice, changed, _vanPrice, texts),
        if (_mode != TripInputMode.privateOnly)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(texts.tripTransfers),
            value: _transfers,
            onChanged: (on) => setState(() => _transfers = on),
          ),
        Heading(texts.tripWhichVan),
        if (vans == null)
          Text(texts.tripTimesFirst, style: const TextStyle(color: AppColors.muted))
        else
          Loaded(
            vans,
            explain: companyError,
            retry: () => ref.invalidate(vansForTripProvider(times!)),
            builder: (vans) => vans.isEmpty ? Text(texts.ownVehicleNone) : _vans(texts, vans),
          ),
        if (_checked && vans?.value != null && van == null) _problem(texts.errorTripChooseVan),
        if (van != null && van.problem == null) ...[
          if (free.isEmpty)
            _problem(texts.errorTripDriver)
          else
            Choice(
              key: ValueKey(van.id),
              label: texts.ownDriver,
              value: driver?.id,
              options: {for (final driver in free) driver.id: driver.fullName},
              onChanged: (id) => setState(() => _driverId = id),
              error: _checked && driver == null ? texts.errorTripDriver : null,
            ),
          ..._seats(texts, van),
          _money(texts, format, van.commissionPercent),
        ],
      ],
    );
  }

  Widget _vans(Texts texts, List<TripVanChoice> vans) => RadioGroup<String>(
    groupValue: _vehicleId,
    onChanged: (id) => setState(() {
      _vehicleId = id;
      _driverId = null;
      _closed = null;
    }),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final van in vans)
            RadioListTile<String>(
              value: van.id,
              enabled: van.problem == null,
              title: Text(texts.tripVanSeats('${van.registrationNumber}, ${van.title}', '${van.seats}')),
              subtitle: switch (van.problem) {
                null => null,
                TripVanChoiceProblem.notApproved => Text(texts.tripVanNotApproved),
                TripVanChoiceProblem.papersEnd => Text(texts.tripVanPapers),
                TripVanChoiceProblem.busy => Text(texts.tripBusy),
                TripVanChoiceProblem.noSeats => Text(texts.errorNoSeats),
              },
            ),
        ],
      ),
    ),
  );

  /// The van as this trip sells it.
  List<TripSeat> _plan(TripVanChoice van) => [
    for (final (index, seat) in van.layout.indexed)
      TripSeat(
        seatNo: index + 1,
        label: seat.label,
        row: seat.row,
        column: seat.column,
        ladies: seat.ladies,
        state: (_closed?.contains(seat.label) ?? seat.closed) ? TripSeatState.blocked : TripSeatState.available,
      ),
  ];

  List<Widget> _seats(Texts texts, TripVanChoice van) {
    final plan = _plan(van);
    final closed = {for (final seat in plan) if (seat.state == TripSeatState.blocked) seat.label};
    return [
      Heading(texts.openSeatsTitle),
      if (van.wholeOnly && _mode != TripInputMode.privateOnly) _problem(texts.errorNoSeats),
      Text(texts.openSeatsHelp, style: const TextStyle(color: AppColors.muted)),
      SeatPlan(
        seats: plan,
        canPick: (_) => true,
        onPick: (seat) => setState(() => _closed = closed.contains(seat.label) ? closed.difference({seat.label}) : {...closed, seat.label}),
      ),
      Semantics(liveRegion: true, child: Text(seatSum(texts, plan), textAlign: TextAlign.center)),
      if (closed.length == plan.length) _problem(texts.errorNoSeatsOpen),
      if (_closed != null) OutlinedButton(onPressed: () => setState(() => _closed = null), child: Text(texts.openSeatsAsVan)),
    ];
  }

  Widget _money(Texts texts, Format format, num percent) {
    final (seat, van) = (_seatPrice, _vanPrice);
    if (seat == null && van == null) return const SizedBox.shrink();
    return Panel(
      children: [
        if (seat != null) ...[
          Line(texts.companySeatPays, format.money(seat)),
          Line(texts.tripCommission('$percent'), format.money(shares(seat, percent).commission)),
          Line(texts.companySeatGet, format.money(shares(seat, percent).rest), big: true),
        ],
        if (seat != null && van != null) const Divider(height: 1),
        if (van != null) ...[
          Line(texts.tripFullVan, format.money(van)),
          Line(texts.tripCommission('$percent'), format.money(shares(van, percent).commission)),
          Line(texts.companyVanGet, format.money(shares(van, percent).rest), big: true),
        ],
      ],
    );
  }

  Widget _price(TextEditingController field, String label, VoidCallback changed, num? amount, Texts texts) => Entry(
    field,
    label: label,
    maxLength: 12,
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    onChanged: changed,
    error: _checked && amount == null ? texts.errorAmount : null,
  );

  Widget _problem(String text) => Semantics(liveRegion: true, child: Text(text, style: const TextStyle(color: AppColors.danger)));

  Widget _row(IconData icon, String name, String value, VoidCallback onTap) => ListTile(
    leading: Icon(icon, color: AppColors.muted),
    title: Text(name, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
    subtitle: Text(value, style: const TextStyle(fontSize: 16, color: AppColors.navy, fontWeight: FontWeight.w600)),
    onTap: onTap,
  );
}
