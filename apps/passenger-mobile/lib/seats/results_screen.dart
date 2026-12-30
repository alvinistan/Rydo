import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart' show Loaded;
import 'data.dart';
import 'filters_screen.dart';
import 'parts.dart';
import 'search.dart';

/// "Colombo to Jaffna", or nothing until both names are known.
String? journeyName(BuildContext context, WidgetRef ref, Search search) {
  final format = Format.of(context);
  if (search.from.isEmpty || search.to.isEmpty) return null;
  final from = ref.watch(placeProvider(search.from)).value;
  final to = ref.watch(placeProvider(search.to)).value;
  return from == null || to == null ? null : Texts.of(context).findTitle(format.place(from), format.place(to));
}

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen(this.search, {super.key, this.daily = false});

  final Search search;
  final bool daily;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  late Filters _filters = _start();

  Filters _start() => Filters()..products.addAll([if (widget.daily) TripOfferProduct.scheduled]);

  Future<void> _more(List<TripOffer> offers) async {
    final chosen = await Navigator.of(context).push<Filters>(MaterialPageRoute(builder: (_) => FiltersScreen(offers, _filters)));
    if (chosen != null && mounted) setState(() => _filters = chosen);
  }

  void _change(void Function(Filters filters) change) => setState(() => change(_filters));

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final search = widget.search;
    final provider = offersProvider(search);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(journeyName(context, ref, search) ?? texts.goSeats, overflow: TextOverflow.ellipsis),
            Text(
              '${Format.of(context).day(search.day)} · ${texts.goPassengers}: ${search.people}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Loaded(ref.watch(provider), retry: () => ref.invalidate(provider), builder: (offers) => _list(texts, offers, provider)),
      ),
    );
  }

  Widget _list(Texts texts, List<TripOffer> offers, FutureProvider<List<TripOffer>> provider) {
    final shown = offers.where(_filters.fits).toList();
    return RefreshIndicator(
      onRefresh: () => ref.refresh(provider.future),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (offers.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  ActionChip(avatar: const Icon(Icons.tune, size: 18), label: Text(texts.findFilters), onPressed: () => _more(offers)),
                  FilterChip(
                    label: Text(texts.findAc),
                    selected: _filters.air.contains(true),
                    onSelected: (_) => _change((filters) => toggle(filters.air, true)),
                  ),
                  FilterChip(
                    label: Text(texts.findAfternoon),
                    selected: _filters.times.contains(PartOfDay.afternoon),
                    onSelected: (_) => _change((filters) => toggle(filters.times, PartOfDay.afternoon)),
                  ),
                  FilterChip(
                    label: Text(texts.findEvening),
                    selected: _filters.times.contains(PartOfDay.evening),
                    onSelected: (_) => _change((filters) => toggle(filters.times, PartOfDay.evening)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: shown.isEmpty
                ? Heading(offers.isEmpty ? texts.findNone : texts.findNoneFiltered)
                : Text(texts.findCount('${widget.search.people}', '${shown.length}'), style: const TextStyle(color: AppColors.muted)),
          ),
          const SizedBox(height: 12),
          if (offers.isEmpty) Text(texts.findNoneHelp),
          if (offers.isNotEmpty && shown.isEmpty)
            OutlinedButton(onPressed: () => setState(() => _filters = Filters()), child: Text(texts.findClear)),
          for (final offer in shown) Padding(padding: const EdgeInsets.only(bottom: 12), child: _OfferCard(offer, widget.search)),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard(this.offer, this.search);

  final TripOffer offer;
  final Search search;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(address('/trips/${offer.id}', {...search.query, 'on': offer.pickup.id, 'off': offer.dropoff.id})),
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
                  Text(offer.vehicle, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Pill(texts.findVerified, AppColors.greenText),
                ],
              ),
              RouteLines.stops(offer.pickup, offer.dropoff),
              Text(
                [
                  offer.airConditioned ? texts.findAc : texts.findNoAc,
                  offer.product == TripOfferProduct.scheduled ? texts.findDaily : texts.findReturn,
                  if (offer.luggagePieces case final bags?) texts.findBags('$bags'),
                ].join(' · '),
              ),
              const Divider(height: 1),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texts.findSeatsLeft('${offer.freeSeats}'),
                        style: const TextStyle(color: AppColors.greenText, fontWeight: FontWeight.w600),
                      ),
                      Text(offer.company, style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Format.of(context).money(offer.seatPrice!), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      Text(texts.findPerSeat, style: const TextStyle(color: AppColors.muted)),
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
