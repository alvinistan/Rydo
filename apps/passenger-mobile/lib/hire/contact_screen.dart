import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/search.dart';
import '../seats/trip_screens.dart';

/// Women and men are null when it is not said.
typedef Contact = ({String name, String phone, int people, int? women, int? men});

/// A van at its fixed price.
class BookVanScreen extends ConsumerStatefulWidget {
  const BookVanScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  ConsumerState<BookVanScreen> createState() => _BookVanScreenState();
}

class _BookVanScreenState extends ConsumerState<BookVanScreen> {
  /// One key for each version of the form, so that a second try after a lost answer cannot book twice.
  String _key = newKey();

  @override
  Widget build(BuildContext context) {
    final offer = widget.trip.offer;
    final on = chosenStop(widget.trip, TripStopKind.pickup, widget.query['on']);
    final off = chosenStop(widget.trip, TripStopKind.dropoff, widget.query['off']);
    return _ContactForm(
      route: RouteLines.stops(on, off),
      van: '${offer.vehicle}, ${offer.company}',
      price: offer.wholeVehiclePrice!,
      people: Search.read(widget.query).people,
      seats: offer.seats,
      onChanged: () => _key = newKey(),
      book: (contact) async {
        try {
          final booking = await ref.read(apiProvider).bookings.bookVan(
            idempotencyKey: _key,
            body: VanBookingInput(
              tripId: offer.id,
              pickupStopId: on.id,
              dropoffStopId: off.id,
              passengers: contact.people,
              fullName: contact.name,
              phone: contact.phone,
              women: contact.women,
              men: contact.men,
            ),
          );
          return booking.id;
        } catch (e) {
          // A refusal is final for this key. After a lost connection the same key finds the booking, if there is one.
          if (errorCode(e) != null) _key = newKey();
          ref.invalidate(offerProvider(offer.id));
          rethrow;
        }
      },
    );
  }
}

/// A van at the price that its owner named.
class AcceptScreen extends ConsumerWidget {
  const AcceptScreen(this.request, this.quoteId, {super.key});

  final HireRequest request;
  final String quoteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = request.quotes.where((quote) => quote.id == quoteId && quote.status == HireQuoteStatus.offered).firstOrNull;
    if (quote == null) {
      return StepScaffold(title: Texts.of(context).hireButton, children: [Text(Texts.of(context).errorVanGone)]);
    }
    return _ContactForm(
      route: RouteLines(from: request.from, leaves: request.departsAt, to: request.to, arrives: request.arrivesAt),
      van: '${quote.vehicle}, ${quote.company}',
      price: quote.price,
      group: request.passengers,
      book: (contact) async {
        try {
          final booking = await ref
              .read(apiProvider)
              .fullVanHire
              .acceptHireQuote(id: quoteId, body: HireAcceptance(fullName: contact.name, phone: contact.phone, women: contact.women, men: contact.men));
          return booking.bookingId;
        } finally {
          ref.invalidate(hireRequestsProvider);
        }
      },
    );
  }
}

/// Loads the person, so that the form is filled in already.
class _ContactForm extends ConsumerWidget {
  const _ContactForm({required this.route, required this.van, required this.price, required this.book, this.people, this.group, this.seats, this.onChanged});

  final Widget route;
  final String van;
  final num price;

  /// Gives the id of the booking.
  final Future<String> Function(Contact contact) book;

  /// Only where the number of passengers can still change.
  final int? people;

  /// Where it is known.
  final int? group;
  final int? seats;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me.value case final me?) return _Form(this, me);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).hireButton)),
      body: Center(child: Loaded(me, retry: () => ref.invalidate(meProvider), builder: (_) => const SizedBox.shrink())),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.form, this.me);

  final _ContactForm form;
  final Me me;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> with Saving {
  late final _name = TextEditingController(text: widget.me.fullName);
  late final _phone = TextEditingController(text: widget.me.phone);
  late final _people = TextEditingController(text: '${widget.form.people ?? widget.form.group ?? 1}');
  final _women = TextEditingController();
  final _men = TextEditingController();
  bool _checked = false;

  @override
  get changes => bookingsProvider;

  @override
  void dispose() {
    for (final controller in [_name, _phone, _people, _women, _men]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() => widget.form.onChanged?.call());

  int get _count => int.tryParse(_people.text) ?? 0;

  bool get _tooMany => _count > (widget.form.seats ?? _count);

  bool get _wrongGroup => (int.tryParse(_women.text) ?? 0) + (int.tryParse(_men.text) ?? 0) > _count;

  Future<void> _book() async {
    setState(() => _checked = true);
    final phone = parseMobileNumber(_phone.text);
    if (_name.text.trim().isEmpty || phone == null || _count < 1 || _tooMany || _wrongGroup) return;
    late String booking;
    final contact = (name: _name.text.trim(), phone: phone, people: _count, women: int.tryParse(_women.text), men: int.tryParse(_men.text));
    final booked = await run(() async => booking = await widget.form.book(contact));
    // The van is held now, so "back" must not lead here.
    if (booked && mounted) context.go('/bookings/$booking/pay');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final form = widget.form;
    return StepScaffold(
      title: texts.hireButton,
      footer: [
        Line(texts.payTotal, Format.of(context).money(form.price), big: true),
        FilledButton(onPressed: busy ? null : _book, child: Text(texts.whoPay)),
      ],
      children: [
        Panel(children: [form.route, Text(form.van, style: const TextStyle(fontWeight: FontWeight.w600))]),
        Panel(
          title: texts.hireContact,
          children: [
            if (form.people != null)
              TextField(
                controller: _people,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                onChanged: (_) => _changed(),
                decoration: InputDecoration(
                  labelText: texts.goPassengers,
                  errorText: !_checked ? null : _tooMany ? texts.errorVanSmall : _count < 1 ? texts.errorPassengers : null,
                ),
              ),
            for (final (controller, label) in [(_women, texts.hireWomen), (_men, texts.hireMen)])
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                onChanged: (_) => _changed(),
                decoration: InputDecoration(
                  labelText: label,
                  errorText: _checked && _count > 0 && controller == _men && _wrongGroup ? texts.errorGroup : null,
                  errorMaxLines: 3,
                ),
              ),
            Entry(
              _name,
              label: texts.fullName,
              capitals: TextCapitalization.words,
              onChanged: _changed,
              error: _checked && _name.text.trim().isEmpty ? texts.errorFullName : null,
            ),
            Entry(
              _phone,
              label: texts.phoneNumber,
              keyboard: TextInputType.phone,
              maxLength: 20,
              onChanged: _changed,
              error: _checked && parseMobileNumber(_phone.text) == null ? texts.errorPhone : null,
            ),
          ],
        ),
        Text(texts.whoPrivacy, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}
