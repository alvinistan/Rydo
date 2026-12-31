import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart' show Entry;
import 'data.dart';
import 'draft.dart' show amount, earnings;
import 'parts.dart';
import 'review_screens.dart' show RatingLine;
import 'words.dart';

String offersPath(bool owner) => owner ? '/share/offers' : '/car-offers';

String _name(Texts texts, CarPriceOffer offer, bool owner) =>
    !owner ? offer.owner : (offer.passenger.isEmpty ? texts.offerSomebody : offer.passenger);

/// Whether this side has to do something now.
bool waitsFor(CarPriceOffer offer, {required bool owner}) =>
    owner ? offer.status == CarPriceOfferStatus.sent : offer.status == CarPriceOfferStatus.countered || isAgreed(offer);

class _State extends StatelessWidget {
  const _State(this.offer, this.owner);

  final CarPriceOffer offer;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    if (offer.bookingId != null) return Pill(texts.seatBooked, AppColors.greenText);
    return switch (offer.status) {
      CarPriceOfferStatus.sent || CarPriceOfferStatus.countered =>
        waitsFor(offer, owner: owner) ? Pill(texts.offerYourTurn, AppColors.orangeText) : Pill(texts.offerWaiting, AppColors.muted),
      CarPriceOfferStatus.accepted => Pill(texts.offerAgreed, AppColors.greenText),
      CarPriceOfferStatus.refused => Pill(texts.offerRefused, AppColors.danger),
      CarPriceOfferStatus.withdrawn => Pill(texts.offerWithdrawn, AppColors.muted),
      CarPriceOfferStatus.expired => Pill(texts.offerExpired, AppColors.muted),
    };
  }
}

String? _until(BuildContext context, CarPriceOffer offer) {
  if (offer.until == null || offer.bookingId != null) return null;
  final texts = Texts.of(context);
  final time = Format.of(context).dayTime(offer.until!);
  return offer.status == CarPriceOfferStatus.accepted ? texts.offerBookUntil(time) : texts.offerUntil(time);
}

/// All offers of this person, or for the trips of this owner. The open ones come first.
class PriceOffersScreen extends ConsumerWidget {
  const PriceOffersScreen({super.key, required this.owner});

  final bool owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final provider = priceOffersProvider(owner);
    return Scaffold(
      appBar: AppBar(title: Text(owner ? texts.offerReceived : texts.offerMine)),
      body: SafeArea(
        child: Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          explain: offerErrorText,
          builder: (offers) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (offers.isEmpty) Note(owner ? texts.offerReceivedNone : texts.offerNone),
                for (final offer in offers) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(context, texts, offer)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Texts texts, CarPriceOffer offer) {
    final format = Format.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('${offersPath(owner)}/${offer.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [Text(_name(texts, offer, owner), style: const TextStyle(fontWeight: FontWeight.w600)), _State(offer, owner)],
              ),
              Text(journeyText(context, offer.from, offer.to)),
              Note('${format.dayTime(offer.departsAt)} · ${texts.offerSeats('${offer.seats}')}'),
              if (offer.passengerRating case final rating?) RatingLine(rating),
              Text(texts.offerEach(format.money(offer.seatPrice)), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (waitsFor(offer, owner: owner))
                if (_until(context, offer) case final until?) Warning(until),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown where an owner already is, only while somebody waits.
class OffersToAnswer extends ConsumerWidget {
  const OffersToAnswer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final waiting = (ref.watch(priceOffersProvider(true)).value ?? const []).where((offer) => waitsFor(offer, owner: true)).length;
    return OutlinedButton.icon(
      onPressed: () => context.push(offersPath(true)),
      icon: const Icon(Icons.swap_horiz),
      label: Text(waiting == 0 ? texts.offerReceived : texts.offerToAnswer('$waiting'), textAlign: TextAlign.center),
    );
  }
}

/// A price between two limits, with a button on each side for small steps.
class _PriceEntry extends StatelessWidget {
  const _PriceEntry(this.controller, {required this.low, required this.high, required this.onChanged});

  final TextEditingController controller;
  final num low;
  final num high;
  final VoidCallback onChanged;

  void _step(int by) {
    final next = ((amount(controller.text) ?? high) + by).clamp(low, high);
    controller.text = '$next';
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final typed = amount(controller.text);
    final range = texts.offerRange(format.money(low), format.money(high));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 8,
          children: [
            IconButton.outlined(tooltip: texts.offerLess, onPressed: typed != null && typed <= low ? null : () => _step(-50), icon: const Icon(Icons.remove)),
            Expanded(
              child: Entry(
                controller,
                label: texts.offerPrice,
                maxLength: 12,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: onChanged,
              ),
            ),
            IconButton.outlined(tooltip: texts.offerMore, onPressed: typed != null && typed >= high ? null : () => _step(50), icon: const Icon(Icons.add)),
          ],
        ),
        if (_allowed(controller, low, high) == null) Problem(range) else Note(range),
      ],
    );
  }
}

num? _allowed(TextEditingController controller, num low, num high) {
  final price = amount(controller.text);
  return price != null && price >= low && price <= high ? price : null;
}

String? _message(TextEditingController controller) => controller.text.trim().isEmpty ? null : controller.text.trim();

/// A passenger names a lower price for a number of seats.
class MakeOfferScreen extends ConsumerStatefulWidget {
  const MakeOfferScreen(this.id, this.query, {super.key});

  final String id;
  final Map<String, String> query;

  @override
  ConsumerState<MakeOfferScreen> createState() => _MakeOfferScreenState();
}

class _MakeOfferScreenState extends ConsumerState<MakeOfferScreen> {
  /// The offer that this person already has. The screen stays with it when it ends, to show how.
  String? _open;

  @override
  Widget build(BuildContext context) {
    final MakeOfferScreen(:id, :query) = widget;
    final trip = ref.watch(carOfferProvider(id));
    final mine = ref.watch(priceOffersProvider(false));
    if ((trip.value, mine.value) case (final trip?, final mine?)) {
      _open ??= mine.where((offer) => offer.tripId == id && (waitsFor(offer, owner: true) || waitsFor(offer, owner: false))).firstOrNull?.id;
      if (_open case final open?) return PriceOfferScreen(open, owner: false);
      final seats = (query['seats'] ?? '').split(',').where((seat) => seat.isNotEmpty).length;
      if (trip.lowestOffer case final low? when seats > 0) return _MakeOffer(trip, seats, low);
      return Scaffold(
        appBar: AppBar(title: Text(Texts.of(context).offerMake)),
        body: Padding(padding: const EdgeInsets.all(16), child: Text(seats > 0 ? Texts.of(context).errorOfferFixed : Texts.of(context).seatNoneChosen)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).offerMake)),
      body: Center(
        child: Loaded<Object>(
          trip.value == null ? trip : mine,
          retry: () => ref.invalidate(trip.value == null ? carOfferProvider(id) : priceOffersProvider(false)),
          explain: offerErrorText,
          builder: (_) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _MakeOffer extends ConsumerStatefulWidget {
  const _MakeOffer(this.trip, this.seats, this.low);

  final CarOfferDetail trip;
  final int seats;
  final num low;

  @override
  ConsumerState<_MakeOffer> createState() => _MakeOfferState();
}

class _MakeOfferState extends ConsumerState<_MakeOffer> with Saving {
  num get _high => widget.trip.offer.seatPrice;

  // In the middle, on a round number, so that both directions are open.
  late final _price = TextEditingController(text: '${(((widget.low + _high) / 100).round() * 50).clamp(widget.low, _high)}');
  final _words = TextEditingController();

  @override
  get changes => offerChanges;

  @override
  String explain(Texts texts, Object error) => offerErrorText(texts, error);

  @override
  void dispose() {
    _price.dispose();
    _words.dispose();
    super.dispose();
  }

  Future<void> _send(num price) async {
    late CarPriceOffer offer;
    final sent = await run(() async {
      offer = await ref.read(apiProvider).carSharingPriceOffers.offerCarSeatPrice(
        id: widget.trip.offer.id,
        body: CarPriceOfferInput(seats: widget.seats, seatPrice: price, message: _message(_words)),
      );
    });
    if (sent && mounted) context.pushReplacement('${offersPath(false)}/${offer.id}');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final price = _allowed(_price, widget.low, _high);
    return StepScaffold(
      title: texts.offerMake,
      subtitle: carName(widget.trip.offer),
      footer: [FilledButton(onPressed: busy || price == null ? null : () => _send(price), child: Text(texts.offerSend))],
      children: [
        Panel(
          title: texts.offerSeats('${widget.seats}'),
          children: [
            Line(texts.offerAsks, format.money(_high)),
            _PriceEntry(_price, low: widget.low, high: _high, onChanged: () => setState(() {})),
            if (price != null) Line(texts.payTotal, format.money(price * widget.seats), big: true),
            Entry(_words, label: texts.offerMessage, maxLength: 300, capitals: TextCapitalization.sentences, onChanged: () {}),
            Note(texts.offerSeen),
          ],
        ),
        Text(texts.offerHow),
        Text(texts.offerOpen),
      ],
    );
  }
}

/// One price offer with every step so far, and what this side can do now.
class PriceOfferScreen extends ConsumerWidget {
  const PriceOfferScreen(this.id, {super.key, required this.owner});

  final String id;
  final bool owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = priceOfferProvider((id: id, owner: owner));
    return StepScaffold(
      title: Texts.of(context).offerTitle,
      children: [
        Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          explain: offerErrorText,
          // A new step starts the form for the answer again.
          builder: (offer) => _Details(offer, owner, key: ValueKey(offer.steps.length)),
        ),
      ],
    );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details(this.offer, this.owner, {super.key});

  final CarPriceOffer offer;
  final bool owner;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> with Saving {
  late final _price = TextEditingController(text: '${widget.offer.seatPrice}');
  final _words = TextEditingController();

  CarPriceOffer get _offer => widget.offer;
  CarSharingPriceOffersClient get _offers => ref.read(apiProvider).carSharingPriceOffers;

  @override
  get changes => offerChanges;

  @override
  String explain(Texts texts, Object error) => offerErrorText(texts, error);

  @override
  void dispose() {
    _price.dispose();
    _words.dispose();
    super.dispose();
  }

  Future<void> _accept() {
    final body = CarPriceAcceptance(seatPrice: _offer.seatPrice);
    return run(() => widget.owner ? _offers.acceptReceivedCarPriceOffer(id: _offer.id, body: body) : _offers.acceptMyCarPriceOffer(id: _offer.id, body: body));
  }

  Future<void> _counter(num price) {
    final body = CarCounterOfferInput(seatPrice: price, message: _message(_words));
    return run(() => widget.owner ? _offers.counterReceivedCarPriceOffer(id: _offer.id, body: body) : _offers.counterMyCarPriceOffer(id: _offer.id, body: body));
  }

  Future<void> _refuse(String question) async {
    if (!await isSure(context, question)) return;
    await run(() => widget.owner ? _offers.refuseReceivedCarPriceOffer(id: _offer.id) : _offers.refuseMyCarPriceOffer(id: _offer.id));
  }

  Future<void> _withdraw(String question) async {
    if (await isSure(context, question)) await run(() => _offers.withdrawMyCarPriceOffer(id: _offer.id));
  }

  /// The passenger sees the whole price. The owner also sees what is left after the commission.
  List<Widget> _money(Texts texts, Format format, num price) {
    final percent = _offer.commissionPercent;
    final money = earnings(price, _offer.seats, percent ?? 0);
    return [
      Line(texts.payTotal, format.money(money.sum), big: percent == null),
      if (percent != null) ...[
        Line(texts.tripCommission('$percent'), format.money(money.commission)),
        Line(texts.tripYouGet, format.money(money.rest), big: true),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final owner = widget.owner;
    final agreed = isAgreed(_offer);
    final answering = !agreed && waitsFor(_offer, owner: owner);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Heading(_name(texts, _offer, owner)),
        Text('${journeyText(context, _offer.from, _offer.to)}, ${format.dayTime(_offer.departsAt)}'),
        Note('${_offer.car} · ${texts.offerSeats('${_offer.seats}')}'),
        if (owner) RatingLine(_offer.passengerRating),
        Align(alignment: AlignmentDirectional.centerStart, child: _State(_offer, owner)),
        if (_until(context, _offer) case final until?) Text(until, style: const TextStyle(fontWeight: FontWeight.w600)),
        for (final step in _offer.steps) _step(texts, format, step),
        Panel(
          title: texts.offerEach(format.money(_offer.seatPrice)),
          children: [
            ..._money(texts, format, _offer.seatPrice),
            if (answering) ...[
              FilledButton(
                onPressed: busy ? null : _accept,
                child: Text(texts.offerAccept(format.money(_offer.seatPrice)), textAlign: TextAlign.center),
              ),
              OutlinedButton(onPressed: busy ? null : () => _refuse(texts.offerRefuseSure), child: Text(texts.offerRefuse)),
            ],
            if (agreed && owner) Text(texts.offerOwnerAgreed),
            if (agreed && !owner) ...[
              Text(texts.offerOpen),
              FilledButton(onPressed: () => context.push('/cars/${_offer.tripId}?offer=${_offer.id}'), child: Text(texts.offerChoose, textAlign: TextAlign.center)),
            ],
            if (_offer.bookingId case final booking? when !owner)
              OutlinedButton(onPressed: () => context.push('/car-bookings/$booking'), child: Text(texts.rideBooked)),
          ],
        ),
        if (answering)
          if (_offer.lowestPrice case final low?) _counterPanel(texts, format, low) else Text(texts.offerLastWord),
        if (!owner && (agreed || _offer.status == CarPriceOfferStatus.sent))
          OutlinedButton(onPressed: busy ? null : () => _withdraw(texts.offerTakeBackSure), child: Text(texts.offerTakeBack, textAlign: TextAlign.center)),
        Note(texts.offerKept),
      ],
    );
  }

  Widget _counterPanel(Texts texts, Format format, num low) {
    final high = _offer.askedPrice;
    final price = _allowed(_price, low, high);
    return Panel(
      title: texts.offerCounter,
      children: [
        _PriceEntry(_price, low: low, high: high, onChanged: () => setState(() {})),
        if (price != null) ..._money(texts, format, price),
        Entry(_words, label: texts.offerMessage, maxLength: 300, capitals: TextCapitalization.sentences, onChanged: () {}),
        OutlinedButton(
          onPressed: busy || price == null || price == _offer.seatPrice ? null : () => _counter(price),
          child: Text(texts.offerCounterSend, textAlign: TextAlign.center),
        ),
      ],
    );
  }

  Widget _step(Texts texts, Format format, CarPriceOfferStep step) {
    final time = format.dayTime(step.at);
    if (step.action == CarPriceOfferStepAction.expire) return Center(child: Note('${texts.offerExpired}, $time'));
    final mine = step.byPassenger != widget.owner;
    final what = switch (step.action) {
      CarPriceOfferStepAction.offer || CarPriceOfferStepAction.counter => texts.offerEach(format.money(step.seatPrice ?? 0)),
      CarPriceOfferStepAction.accept => texts.offerAccepted,
      CarPriceOfferStepAction.refuse => texts.offerRefused,
      _ => texts.offerWithdrawn,
    };
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: 0.85,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mine ? AppColors.blue.withValues(alpha: 0.1) : Colors.white,
            border: mine ? null : Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Note('${mine ? texts.offerYou : _name(texts, _offer, widget.owner)}, $time'),
                Text(what, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                if (step.message case final message?) Text(message),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
