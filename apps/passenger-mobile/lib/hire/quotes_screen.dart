import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/parts.dart';
import '../share/parts.dart' show Loaded, Panel;

/// Shows one own request once it is loaded.
class RequestLoader extends ConsumerWidget {
  const RequestLoader(this.id, this.builder, {super.key});

  final String id;
  final Widget Function(HireRequest request) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(hireRequestProvider(id));
    if (request.value case final request?) return builder(request);
    return Scaffold(
      appBar: AppBar(title: Text(Texts.of(context).hireAskTitle)),
      body: Center(child: Loaded(request, retry: () => ref.invalidate(hireRequestProvider(id)), builder: builder)),
    );
  }
}

/// The prices of the owners for one request, the cheapest first.
class QuotesScreen extends ConsumerStatefulWidget {
  const QuotesScreen(this.request, {super.key});

  final HireRequest request;

  @override
  ConsumerState<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends ConsumerState<QuotesScreen> with Saving {
  @override
  get changes => hireRequestProvider(widget.request.id);

  Future<void> _stop() async {
    final stopped = await run(() async {
      await ref.read(apiProvider).fullVanHire.cancelHireRequest(id: widget.request.id);
      ref.invalidate(hireRequestsProvider);
    });
    if (stopped && mounted) context.go('/my-trips');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final request = widget.request;
    final open = request.status == HireRequestStatus.open && request.pricesUntil.isAfter(DateTime.now());
    final paying = request.quotes.any((quote) => quote.status == HireQuoteStatus.accepted);
    final quotes = [
      for (final quote in request.quotes)
        if (quote.status == HireQuoteStatus.accepted || open && quote.status == HireQuoteStatus.offered) quote,
    ];
    return StepScaffold(
      title: open && quotes.isNotEmpty ? texts.hirePrices('${quotes.length}') : texts.hireAskTitle,
      subtitle: texts.findTitle(format.place(request.from), format.place(request.to)),
      footer: open && !paying ? [TextButton(onPressed: busy ? null : _stop, child: Text(texts.hireStop))] : null,
      children: [
        Panel(
          children: [
            RouteLines(from: request.from, leaves: request.departsAt, to: request.to, arrives: request.arrivesAt),
            Text(
              [
                texts.hirePeople('${request.passengers}'),
                texts.findBags('${request.largeBags}'),
                if (request.airConditioned) texts.findAc,
              ].join(' · '),
            ),
            if (request.note case final note?) Text(note, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
        if (open && quotes.isEmpty) Semantics(liveRegion: true, child: Text(texts.hireWaiting(format.dayTime(request.answersUntil)))),
        if (!open && request.status != HireRequestStatus.accepted) Text(texts.errorHireEnded),
        for (final quote in quotes) _quote(texts, format, quote, locked: paying),
        if (open && quotes.isNotEmpty && !paying)
          Text(texts.hireValid(format.dayTime(request.pricesUntil)), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }

  Widget _quote(Texts texts, Format format, HireQuote quote, {required bool locked}) {
    final items = [(texts.hireFuel, quote.fuelIncluded), (texts.hireTolls, quote.tollsIncluded), (texts.hireParking, quote.parkingIncluded)];
    final included = [
      for (final (name, yes) in items)
        if (yes) name,
      if (quote.waitingHoursIncluded > 0) texts.hireWaitingHours('${quote.waitingHoursIncluded}'),
    ];
    final extra = [
      for (final (name, yes) in items)
        if (!yes) name,
      if (quote.extraHourPrice case final price?) texts.hireExtraHour(format.money(price)),
    ];
    final paid = widget.request.status == HireRequestStatus.accepted;
    return Panel(
      children: [
        Line(quote.company, format.money(quote.price), big: true),
        Text(
          [quote.vehicle, texts.tripSeatCount('${quote.seats}'), quote.airConditioned ? texts.findAc : texts.findNoAc].join(' · '),
          style: const TextStyle(color: AppColors.muted),
        ),
        if (included.isNotEmpty) Text('${texts.hireIncluded}: ${included.join(', ')}', style: const TextStyle(color: AppColors.greenText)),
        if (extra.isNotEmpty) Text('${texts.hireExtra}: ${extra.join(', ')}'),
        if (quote.status == HireQuoteStatus.accepted) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pill(paid ? texts.hireBooked : texts.hireBeingPaid, paid ? AppColors.greenText : AppColors.orangeText),
          ),
          if (quote.bookingId case final booking?)
            FilledButton(
              onPressed: () => context.push(paid ? '/bookings/$booking/tickets' : '/bookings/$booking/pay'),
              child: Text(paid ? texts.ticketShow : texts.minePay),
            ),
        ] else if (!locked)
          FilledButton(onPressed: () => context.push('/hire/${widget.request.id}/accept/${quote.id}'), child: Text(texts.hireAccept)),
      ],
    );
  }
}
