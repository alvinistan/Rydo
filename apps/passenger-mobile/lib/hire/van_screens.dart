import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/parts.dart';
import '../seats/rating_screens.dart';
import '../seats/results_screen.dart';
import '../seats/search.dart';
import '../seats/trip_screens.dart';

/// Whole vans with a fixed price. Whoever needs something else asks the owners.
class VanListScreen extends ConsumerWidget {
  const VanListScreen(this.search, {super.key});

  final Search search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final provider = fullVansProvider(search);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(journeyName(context, ref, search) ?? texts.goVan, overflow: TextOverflow.ellipsis),
            Text(
              '${Format.of(context).day(search.day)} · ${texts.goPassengers}: ${search.people}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          builder: (vans) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Semantics(
                  liveRegion: true,
                  child: vans.isEmpty ? Heading(texts.hireNone) : Text(texts.hireCount('${vans.length}'), style: const TextStyle(color: AppColors.muted)),
                ),
                for (final van in vans) Padding(padding: const EdgeInsets.only(top: 12), child: _VanCard(van, search)),
                const SizedBox(height: 24),
                Panel(
                  title: texts.hireOther,
                  children: [
                    Text(texts.hireOtherHelp),
                    OutlinedButton(onPressed: () => context.push(address('/hire', search.query)), child: Text(texts.hireAsk)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VanCard extends StatelessWidget {
  const _VanCard(this.van, this.search);

  final TripOffer van;
  final Search search;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(address('/full-van/${van.id}', {...search.query, 'on': van.pickup.id, 'off': van.dropoff.id})),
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
                  Text(van.vehicle, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Pill(texts.findVerified, AppColors.greenText),
                ],
              ),
              RouteLines.stops(van.pickup, van.dropoff),
              Text([van.airConditioned ? texts.findAc : texts.findNoAc, texts.tripSeatCount('${van.seats}')].join(' · ')),
              const Divider(height: 1),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(rated(context, van.company, van.rating), style: const TextStyle(color: AppColors.muted)),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Format.of(context).money(van.wholeVehiclePrice!),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                      Text(texts.hireThePrice, style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VanScreen extends ConsumerWidget {
  const VanScreen(this.trip, this.query, {super.key});

  final TripOfferDetail trip;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final offer = trip.offer;
    final on = chosenStop(trip, TripStopKind.pickup, query['on']);
    final off = chosenStop(trip, TripStopKind.dropoff, query['off']);
    return StepScaffold(
      title: texts.tripDetailsTitle,
      footer: [
        Line(texts.payTotal, Format.of(context).money(offer.wholeVehiclePrice!), big: true),
        FilledButton(
          onPressed: () async {
            final path = address('/full-van/${offer.id}/book', {...query, 'on': on.id, 'off': off.id});
            if (await isLoggedIn(context, ref) && context.mounted) await context.push(path);
          },
          child: Text(texts.hireButton),
        ),
      ],
      children: [
        ...vanHeader(texts, offer),
        Panel(children: [RouteLines.stops(on, off)]),
        Panel(title: texts.hireOnlyYou, children: [if (offer.seatPrice != null) Text(texts.hireFirstNote)]),
        ...vanFacts(texts, trip),
        Panel(title: texts.tripCancelling, children: [CancelTerms(offer.freeCancellationHours, offer.lateRefundPercent)]),
      ],
    );
  }
}
