import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../share/parts.dart' show Loaded;
import 'data.dart';
import 'parts.dart';
import 'search.dart';

/// Offers only choices that make a difference between the vans that were found.
class FiltersScreen extends ConsumerStatefulWidget {
  const FiltersScreen(this.offers, this.start, {super.key});

  final List<TripOffer> offers;
  final Filters start;

  @override
  ConsumerState<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends ConsumerState<FiltersScreen> {
  late Filters _filters = widget.start.copy();
  late final _lowest = TextEditingController(text: _filters.lowest?.toString());
  late final _highest = TextEditingController(text: _filters.highest?.toString());

  @override
  void dispose() {
    _lowest.dispose();
    _highest.dispose();
    super.dispose();
  }

  Widget _group(String title, List<Widget> choices) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [Heading(title), Wrap(spacing: 8, runSpacing: 4, children: choices)],
  );

  Widget _choice<T>(String name, Set<T> chosen, T value) =>
      FilterChip(label: Text(name), selected: chosen.contains(value), onSelected: (_) => setState(() => toggle(chosen, value)));

  Widget _price(String label, TextEditingController controller, void Function(num? price) save) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
    onChanged: (text) => setState(() => save(num.tryParse(text))),
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final offers = widget.offers;
    final brands = {for (final offer in offers) offer.brand}.toList()..sort();
    final count = offers.where(_filters.fits).length;
    return StepScaffold(
      title: texts.findFilters,
      background: Colors.white,
      footer: [
        FilledButton(onPressed: () => Navigator.pop(context, _filters), child: Text(texts.findShow('$count'))),
        TextButton(
          onPressed: () => setState(() {
            _filters = Filters();
            _lowest.clear();
            _highest.clear();
          }),
          child: Text(texts.findClear),
        ),
      ],
      children: [
        _group(texts.findKind, [
          _choice(texts.findReturn, _filters.products, TripOfferProduct.returnTrip),
          _choice(texts.findDaily, _filters.products, TripOfferProduct.scheduled),
        ]),
        _group(texts.findAir, [_choice(texts.findAc, _filters.air, true), _choice(texts.findNoAc, _filters.air, false)]),
        Loaded(
          ref.watch(catalogueProvider),
          retry: () => ref.invalidate(catalogueProvider),
          builder: (catalogue) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _group(texts.findSize, [
                for (final size in catalogue.sizes)
                  if (offers.any((offer) => offer.categoryId == size.id))
                    _choice(
                      '${format.own(size.name, size.nameTa, size.nameSi)}, ${size.minPassengerSeats}–${size.maxPassengerSeats}',
                      _filters.sizes,
                      size.id,
                    ),
              ]),
              if (offers.any((offer) => isHighRoof(offer) || offer.features.isNotEmpty))
                _group(texts.findComfort, [
                  if (offers.any(isHighRoof))
                    FilterChip(
                      label: Text(texts.findHighRoof),
                      selected: _filters.highRoof,
                      onSelected: (on) => setState(() => _filters.highRoof = on),
                    ),
                  for (final comfort in catalogue.comforts)
                    if (offers.any((offer) => offer.features.contains(comfort.id)))
                      _choice(format.own(comfort.name, comfort.nameTa, comfort.nameSi), _filters.comforts, comfort.id),
                ]),
            ],
          ),
        ),
        _group(texts.findBrand, [for (final brand in brands) _choice(brand, _filters.brands, brand)]),
        Heading(texts.findPrice),
        Row(
          spacing: 12,
          children: [
            Expanded(child: _price(texts.findPriceFrom, _lowest, (price) => _filters.lowest = price)),
            Expanded(child: _price(texts.findPriceTo, _highest, (price) => _filters.highest = price)),
          ],
        ),
      ],
    );
  }
}
