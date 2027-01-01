import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'forms.dart';
import 'papers.dart';
import 'saving.dart';
import 'screens.dart';
import 'seat_plan.dart';
import 'theme.dart';

extension VehicleState on Vehicle {
  bool get complete => !isOpen(verificationStatus.value) || (missingDocuments.isEmpty && photos.length >= SaveVehiclePhotoView.values.length);

  bool get suspended => operatingStatus == VehicleOperatingStatus.suspended;

  bool get open => isOpen(verificationStatus.value) && !suspended;

  /// The saved vehicle as input, so that a screen can change a part and keep the rest.
  Map<String, Object?> get input => {
    'variantId': variantId,
    'registrationNumber': registrationNumber,
    'manufactureYear': manufactureYear,
    'passengerSeats': declaredSeats,
    'airConditioned': airConditioned,
    'features': features,
    'luggagePieces': ?luggagePieces,
    'luggageNote': ?luggageNote,
    'colour': ?colour,
    'fuelType': ?fuelType,
    'transmission': ?transmission,
  };
}

final variantsProvider = FutureProvider.autoDispose<List<VehicleVariant>>(
  (ref) => ref.watch(apiProvider).vehicleCatalogue.listVehicleVariants(),
  retry: (_, _) => null,
);

/// Seat layouts to start from, for a van with this many passenger seats.
final seatTemplatesProvider = FutureProvider.autoDispose.family<List<SeatTemplateView>, int>(
  (ref, seats) => ref.watch(apiProvider).vehicles.listSeatTemplates(seats: seats),
  retry: (_, _) => null,
);

/// What is printed on the registration certificate.
class VehicleForm extends ConsumerStatefulWidget {
  const VehicleForm({super.key, this.vehicle, required this.changes, required this.onDone, this.countsDriver = false});

  final Vehicle? vehicle;

  /// What to load again after a change.
  final ProviderOrFamily changes;

  /// People count the seats of a car with the driver. Everywhere else only passenger seats count.
  final bool countsDriver;
  final void Function(String id) onDone;

  @override
  ConsumerState<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends ConsumerState<VehicleForm> with Saving {
  late final _year = TextEditingController(text: widget.vehicle?.manufactureYear.toString());
  late final _plate = TextEditingController(text: widget.vehicle?.registrationNumber);
  late final _seats = TextEditingController(text: widget.vehicle == null ? null : '${widget.vehicle!.declaredSeats + _driver}');
  late bool _air = widget.vehicle?.airConditioned ?? true;
  late String? _model = widget.vehicle?.title;
  late String? _variant = widget.vehicle?.variantId;
  late SeatTemplate _template = widget.vehicle?.seatTemplate ?? SeatTemplate.standard;
  bool _checked = false;

  @override
  get changes => widget.changes;

  int get _driver => widget.countsDriver ? 1 : 0;

  bool get _yearFine => _between(_year.text, 1950, DateTime.now().year + 1);
  bool get _seatsFine => _between(_seats.text, 1 + _driver, 60 + _driver);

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
    final vehicle = widget.vehicle;
    final vehicles = ref.read(apiProvider).vehicles;
    final body = VehicleInput.fromJson({
      ...vehicle?.input ?? const {'features': <String, Object?>{}},
      'variantId': _variant,
      'registrationNumber': _plate.text.trim(),
      'manufactureYear': int.parse(_year.text.trim()),
      'passengerSeats': int.parse(_seats.text.trim()) - _driver,
      'airConditioned': _air,
      if (!widget.countsDriver) 'seatTemplate': _template.toJson(),
    });
    late Vehicle saved;
    final done = await run(() async => saved = await (vehicle == null ? vehicles.addVehicle(body: body) : vehicles.updateVehicle(id: vehicle.id, body: body)));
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
          label: widget.countsDriver ? texts.shareSeats : texts.ownSeats,
          maxLength: 2,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && !_seatsFine ? texts.errorSeats : null,
        ),
        Text(widget.countsDriver ? texts.shareSeatsHint : texts.ownSeatsHint, style: const TextStyle(color: AppColors.muted)),
        if (!widget.countsDriver && _seatsFine) _layout(texts, int.parse(_seats.text.trim())),
        if (!widget.countsDriver)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(texts.ownAc),
            value: _air,
            onChanged: (on) => setState(() => _air = on),
          ),
        FilledButton(onPressed: busy ? null : _save, child: Text(texts.save)),
      ],
    );
  }

  Widget _layout(Texts texts, int seats) {
    final templates = ref.watch(seatTemplatesProvider(seats)).value ?? const <SeatTemplateView>[];
    if (templates.isEmpty) return const SizedBox.shrink();
    final shown = templates.where((one) => one.template == _template).firstOrNull;
    final plan = shown == null ? null : vanPlan(shown.seats);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Heading(texts.layoutChoose),
        RadioGroup<SeatTemplate>(
          groupValue: shown?.template ?? SeatTemplate.custom,
          onChanged: (template) => setState(() => _template = template!),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final template in [for (final one in templates) one.template, SeatTemplate.custom])
                  RadioListTile<SeatTemplate>(
                    value: template,
                    title: Text(templateName(texts, template).$1),
                    subtitle: Text(template == SeatTemplate.custom ? texts.layoutCustomApp : templateName(texts, template).$2),
                  ),
              ],
            ),
          ),
        ),
        if (plan != null) ...[SeatPlan(seats: plan), Text(seatSum(texts, plan), textAlign: TextAlign.center)],
      ],
    );
  }
}

/// The papers of a vehicle, each with a button to send it.
class VehiclePapersPanel extends ConsumerStatefulWidget {
  const VehiclePapersPanel(this.vehicle, {super.key, required this.changes, this.optional = const []});

  final Vehicle vehicle;
  final ProviderOrFamily changes;

  /// Papers that not every vehicle needs.
  final List<(AddVehicleDocumentType, String)> optional;

  @override
  ConsumerState<VehiclePapersPanel> createState() => _VehiclePapersPanelState();
}

class _VehiclePapersPanelState extends ConsumerState<VehiclePapersPanel> with Saving {
  @override
  get changes => widget.changes;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final vehicle = widget.vehicle;
    return Panel(
      title: texts.ownVehiclePapers,
      children: [
        for (final (type, name) in [
          (AddVehicleDocumentType.registration, texts.docRegistration),
          (AddVehicleDocumentType.insurance, texts.docInsurance),
          (AddVehicleDocumentType.revenueLicence, texts.docRevenue),
          ...widget.optional,
        ])
          PaperTile(
            name: name,
            type: type.value,
            papers: vehicle.documents,
            ends: type != AddVehicleDocumentType.registration,
            optional: widget.optional.any((paper) => paper.$1 == type),
            busy: busy,
            canSend: !vehicle.suspended && vehicle.verificationStatus != VehicleVerificationStatus.pending,
            run: run,
            send: (file, ends) => ref.read(apiProvider).vehicles.addVehicleDocument(id: vehicle.id, type: type, expiresOn: ends, body: file),
          ),
      ],
    );
  }
}

/// Six photos, which can change until the vehicle is sent for its check.
class VehiclePhotosPanel extends ConsumerStatefulWidget {
  const VehiclePhotosPanel(this.vehicle, {super.key, required this.changes});

  final Vehicle vehicle;
  final ProviderOrFamily changes;

  @override
  ConsumerState<VehiclePhotosPanel> createState() => _VehiclePhotosPanelState();
}

class _VehiclePhotosPanelState extends ConsumerState<VehiclePhotosPanel> with Saving {
  @override
  get changes => widget.changes;

  Future<void> _photo(SaveVehiclePhotoView view) => choosePicture(
    context,
    (read) => run(() async {
      if (await read() case final file?) await ref.read(apiProvider).vehicles.saveVehiclePhoto(id: widget.vehicle.id, view: view, body: file);
    }),
  );

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final sent = {for (final photo in widget.vehicle.photos) photo.value};
    return Panel(
      title: texts.ownPhotos,
      children: [
        for (final (view, name) in [
          (SaveVehiclePhotoView.front, texts.viewFront),
          (SaveVehiclePhotoView.back, texts.viewBack),
          (SaveVehiclePhotoView.left, texts.viewLeft),
          (SaveVehiclePhotoView.right, texts.viewRight),
          (SaveVehiclePhotoView.insideFront, texts.viewInsideFront),
          (SaveVehiclePhotoView.insideSeats, texts.viewInsideSeats),
        ]) ...[
          StateRow(
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            StateLabel.paper(texts, sent.contains(view.value) ? DocumentStatus.pending : null),
          ),
          if (widget.vehicle.open)
            OutlinedButton(
              onPressed: busy ? null : () => _photo(view),
              child: Text(
                sent.contains(view.value) ? texts.paperReplace : texts.paperUpload,
                semanticsLabel: '${sent.contains(view.value) ? texts.paperReplace : texts.paperUpload}: $name',
              ),
            ),
        ],
      ],
    );
  }
}
