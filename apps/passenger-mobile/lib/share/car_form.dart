import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart';
import 'registration.dart';

/// What is printed on the registration certificate.
class CarForm extends ConsumerStatefulWidget {
  const CarForm({super.key, this.car, required this.onDone});

  final Vehicle? car;
  final void Function(String id) onDone;

  @override
  ConsumerState<CarForm> createState() => _CarFormState();
}

class _CarFormState extends ConsumerState<CarForm> with Saving {
  late final _year = TextEditingController(text: widget.car?.manufactureYear.toString());
  late final _plate = TextEditingController(text: widget.car?.registrationNumber);
  // People count the seats of a car with the driver. Everywhere else only passenger seats count.
  late final _seats = TextEditingController(text: widget.car == null ? null : '${widget.car!.declaredSeats + 1}');
  late String? _model = widget.car?.title;
  late String? _variant = widget.car?.variantId;
  bool _checked = false;

  @override
  get changes => registrationProvider;

  bool get _yearFine => _between(_year.text, 1950, DateTime.now().year + 1);
  bool get _seatsFine => _between(_seats.text, 2, 61);

  static bool _between(String text, int from, int to) {
    final number = int.tryParse(text.trim());
    return number != null && number >= from && number <= to;
  }

  static String _nameOf(VehicleVariant variant) => '${variant.brandName} ${variant.modelName}';

  @override
  void dispose() {
    for (final field in [_year, _plate, _seats]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _checked = true);
    if (_variant == null || !_yearFine || !_seatsFine || _plate.text.trim().isEmpty) return;
    final car = widget.car;
    final vehicles = ref.read(apiProvider).vehicles;
    final body = VehicleInput.fromJson({
      ...car?.input ?? const {'airConditioned': true, 'features': <String, Object?>{}},
      'variantId': _variant,
      'registrationNumber': _plate.text.trim(),
      'manufactureYear': int.parse(_year.text.trim()),
      'passengerSeats': int.parse(_seats.text.trim()) - 1,
    });
    late Vehicle saved;
    final done = await run(() async => saved = await (car == null ? vehicles.addVehicle(body: body) : vehicles.updateVehicle(id: car.id, body: body)));
    if (done) widget.onDone(saved.id);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Loaded(ref.watch(variantsProvider), retry: () => ref.invalidate(variantsProvider), builder: (variants) => _form(texts, variants));
  }

  Widget _form(Texts texts, List<VehicleVariant> variants) {
    final models = variants.map(_nameOf).toSet().toList()..sort();
    final codes = variants.where((variant) => _nameOf(variant) == _model).toList();
    void changed() => setState(() {});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Choice(
          label: texts.ownModel,
          value: _model,
          options: {for (final model in models) model: model},
          onChanged: (model) => setState(() {
            _model = model;
            final left = variants.where((variant) => _nameOf(variant) == model);
            _variant = left.length == 1 ? left.single.id : null;
          }),
          error: _checked && _model == null ? texts.errorNeeded : null,
        ),
        if (codes.length > 1)
          Choice(
            key: ValueKey(_model),
            label: texts.ownVariant,
            value: _variant,
            options: {
              for (final variant in codes) variant.id: [?variant.modelCode, variant.name].where((part) => part.isNotEmpty).join(', '),
            },
            onChanged: (id) => setState(() => _variant = id),
            error: _checked && _variant == null ? texts.errorNeeded : null,
          ),
        Entry(
          _year,
          label: texts.ownYear,
          maxLength: 4,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && !_yearFine ? texts.errorYear : null,
        ),
        Entry(
          _plate,
          label: texts.ownPlate,
          maxLength: 20,
          capitals: TextCapitalization.characters,
          onChanged: changed,
          error: _checked && _plate.text.trim().isEmpty ? texts.errorPlate : null,
        ),
        Entry(
          _seats,
          label: texts.shareSeats,
          maxLength: 2,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && !_seatsFine ? texts.errorSeats : null,
        ),
        Text(texts.shareSeatsHint, style: const TextStyle(color: AppColors.muted)),
        FilledButton(onPressed: busy ? null : _save, child: Text(texts.save)),
      ],
    );
  }
}
