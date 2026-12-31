import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../cash.dart' show amountOf;
import 'data.dart';

/// Passengers who ask for a whole van.
class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return StepScaffold(
      title: texts.leadTitle,
      children: [
        Loaded(
          ref.watch(hireLeadsProvider),
          explain: companyError,
          retry: () => ref.invalidate(hireLeadsProvider),
          builder: (leads) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (leads.isEmpty) Text(texts.leadNone, style: const TextStyle(color: AppColors.muted)),
              for (final lead in leads)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(texts.findTitle(format.place(lead.from), format.place(lead.to)), style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${format.dayTime(lead.departsAt)}, ${texts.hirePeople('${lead.passengers}')}'),
                    trailing: lead.quotes.isEmpty ? const Icon(Icons.chevron_right) : _state(texts, lead).$1,
                    onTap: () => context.push('/company/requests/${lead.id}'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What happened to the price of this company.
(Pill, String Function(String time)) _state(Texts texts, HireRequest lead) => switch (lead.quotes.first.status) {
  HireQuoteStatus.accepted when lead.status == HireRequestStatus.accepted => (Pill(texts.leadPillWon, AppColors.greenText), (_) => texts.leadWon),
  HireQuoteStatus.accepted => (Pill(texts.leadPillPaying, AppColors.orangeText), (_) => texts.leadPaying),
  HireQuoteStatus.offered => (Pill(texts.leadPillSent, AppColors.blue), texts.leadSent),
  _ => (Pill(texts.leadPillLost, AppColors.muted), (_) => texts.leadLost),
};

class RequestScreen extends ConsumerWidget {
  const RequestScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final leads = ref.watch(hireLeadsProvider);
    final lead = leads.value?.where((lead) => lead.id == id).firstOrNull;
    if (lead != null) return lead.quotes.isEmpty ? _Answer(lead, key: ValueKey(id)) : _Answered(lead);
    return StepScaffold(
      title: texts.companyNewHire,
      children: [
        Loaded(leads, explain: companyError, retry: () => ref.invalidate(hireLeadsProvider), builder: (_) => Text(texts.errorHireEnded)),
      ],
    );
  }
}

class _Wishes extends StatelessWidget {
  const _Wishes(this.lead);

  final HireRequest lead;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(
      children: [
        RouteLines(from: lead.from, leaves: lead.departsAt, to: lead.to, arrives: lead.arrivesAt),
        const Divider(height: 1),
        Line(texts.goPassengers, '${texts.hirePeople('${lead.passengers}')}, ${texts.leadBags('${lead.largeBags}')}'),
        if (lead.airConditioned) Line(texts.leadWants, texts.findAc),
        Line(texts.leadDistance, texts.leadKm('${lead.distanceKm}')),
        if (lead.note case final note?) Text(note, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

class _Answer extends ConsumerStatefulWidget {
  const _Answer(this.lead, {super.key});

  final HireRequest lead;

  @override
  ConsumerState<_Answer> createState() => _AnswerState();
}

class _AnswerState extends ConsumerState<_Answer> with Saving {
  final _price = TextEditingController();
  final _waiting = TextEditingController(text: '0');
  final _extraHour = TextEditingController();
  bool _fuel = true;
  bool _tolls = true;
  bool _parking = false;
  String? _vehicleId;
  String? _driverId;
  bool _checked = false;

  @override
  get changes => hireLeadsProvider;

  @override
  String explain(Texts texts, Object error) => companyError(texts, error);

  num? get _amount => switch (amountOf(_price.text)) {
    final amount? when amount > 0 => amount,
    _ => null,
  };
  int? get _hours => switch (int.tryParse(_waiting.text.trim())) {
    final hours? when hours >= 0 && hours <= 12 => hours,
    _ => null,
  };
  num? get _hourPrice => amountOf(_extraHour.text);
  bool get _hourPriceFine => _extraHour.text.trim().isEmpty || (_hourPrice ?? 0) > 0;

  @override
  void dispose() {
    for (final field in [_price, _waiting, _extraHour]) {
      field.dispose();
    }
    super.dispose();
  }

  void _send(HireVanChoice van, HireDriverChoice driver) {
    setState(() => _checked = true);
    final (price, hours) = (_amount, _hours);
    if (price == null || hours == null || !_hourPriceFine) return;
    run(
      () => ref.read(apiProvider).fullVanHire.sendHireQuote(
        body: HireQuoteInput(
          requestId: widget.lead.id,
          vehicleId: van.id,
          driverId: driver.id,
          price: price,
          waitingHoursIncluded: hours,
          extraHourPrice: _extraHour.text.trim().isEmpty ? null : _hourPrice,
          fuelIncluded: _fuel,
          tollsIncluded: _tolls,
          parkingIncluded: _parking,
        ),
      ),
    );
  }

  Future<void> _dismiss() async {
    final router = GoRouter.of(context);
    final done = await run(() => ref.read(apiProvider).fullVanHire.dismissHireLead(id: widget.lead.id));
    if (done) router.canPop() ? router.pop() : router.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final lead = widget.lead;
    final vans = ref.watch(hireVansProvider(lead.id));
    final van = vans.value?.where((van) => van.id == _vehicleId).firstOrNull ?? vans.value?.firstOrNull;
    final driver = van?.drivers.where((driver) => driver.id == _driverId).firstOrNull ?? van?.drivers.firstOrNull;
    return StepScaffold(
      title: texts.companyNewHire,
      subtitle: texts.leadAnswerBy(Format.of(context).dayTime(lead.answersUntil)),
      footer: [
        if (van != null && driver != null) FilledButton(onPressed: busy ? null : () => _send(van, driver), child: Text(texts.leadSend)),
        OutlinedButton(onPressed: busy ? null : _dismiss, child: Text(texts.leadDismiss)),
      ],
      children: [
        _Wishes(lead),
        Loaded(
          vans,
          explain: companyError,
          retry: () => ref.invalidate(hireVansProvider(lead.id)),
          builder: (vans) => van == null || driver == null ? Text(texts.leadNoVan) : _form(texts, vans, van, driver),
        ),
      ],
    );
  }

  Widget _form(Texts texts, List<HireVanChoice> vans, HireVanChoice van, HireDriverChoice driver) {
    final format = Format.of(context);
    void changed() => setState(() {});
    const decimal = TextInputType.numberWithOptions(decimal: true);
    final price = _amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Choice(
          label: texts.ownVan,
          value: van.id,
          options: {for (final van in vans) van.id: texts.tripVanSeats('${van.registrationNumber}, ${van.title}', '${van.seats}')},
          onChanged: (id) => setState(() {
            _vehicleId = id;
            _driverId = null;
          }),
        ),
        Choice(
          key: ValueKey(van.id),
          label: texts.ownDriver,
          value: driver.id,
          options: {for (final driver in van.drivers) driver.id: driver.fullName},
          onChanged: (id) => setState(() => _driverId = id),
        ),
        Entry(_price, label: texts.leadPrice, maxLength: 12, keyboard: decimal, onChanged: changed, error: _checked && price == null ? texts.errorAmount : null),
        Entry(
          _waiting,
          label: texts.leadWaiting,
          maxLength: 2,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && _hours == null ? texts.errorLeadWaiting : null,
        ),
        Entry(_extraHour, label: texts.leadExtraHour, maxLength: 12, keyboard: decimal, onChanged: changed, error: _checked && !_hourPriceFine ? texts.errorAmount : null),
        for (final (name, value, save) in [
          (texts.leadFuel, _fuel, (bool on) => _fuel = on),
          (texts.leadTolls, _tolls, (bool on) => _tolls = on),
          (texts.leadParking, _parking, (bool on) => _parking = on),
        ])
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(name), value: value, onChanged: (on) => setState(() => save(on))),
        for (final trip in van.givesWay)
          Text(
            '${texts.leadGivesWay(texts.findTitle(format.place(trip.from), format.place(trip.to)), format.dayTime(trip.departsAt))} ${texts.leadGivesWayHelp}',
            style: const TextStyle(color: AppColors.orangeText),
          ),
        if (price != null)
          Panel(
            children: [
              Line(texts.tripCommission('${van.commissionPercent}'), format.money(shares(price, van.commissionPercent).commission)),
              Line(texts.tripYouGet, format.money(shares(price, van.commissionPercent).rest), big: true),
            ],
          ),
      ],
    );
  }
}

class _Answered extends ConsumerStatefulWidget {
  const _Answered(this.lead);

  final HireRequest lead;

  @override
  ConsumerState<_Answered> createState() => _AnsweredState();
}

class _AnsweredState extends ConsumerState<_Answered> with Saving {
  @override
  get changes => hireLeadsProvider;

  @override
  String explain(Texts texts, Object error) => companyError(texts, error);

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final lead = widget.lead;
    final quote = lead.quotes.first;
    final (pill, text) = _state(texts, lead);
    return StepScaffold(
      title: texts.leadTitle,
      children: [
        _Wishes(lead),
        Panel(
          title: texts.leadYourPrice,
          children: [
            Align(alignment: AlignmentDirectional.centerStart, child: pill),
            Text(text(format.dayTime(lead.pricesUntil))),
            Line(texts.ownVan, quote.vehicle),
            Line(texts.tripFullVan, format.money(quote.price), big: true),
            if (quote.status == HireQuoteStatus.offered)
              OutlinedButton(
                onPressed: busy ? null : () => run(() => ref.read(apiProvider).fullVanHire.withdrawHireQuote(id: quote.id)),
                child: Text(texts.leadWithdraw),
              ),
          ],
        ),
      ],
    );
  }
}
