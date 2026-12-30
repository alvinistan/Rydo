import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'car_screen.dart';
import 'parts.dart';
import 'registration.dart';

/// Step 4: what the car offers. Then everything that is complete is sent for the check.
class FeaturesScreen extends ConsumerWidget {
  const FeaturesScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).shareFeatures,
    step: 4,
    children: [
      LoadedCar(
        id,
        builder: (registration, car) => Loaded(
          ref.watch(featuresProvider),
          retry: () => ref.invalidate(featuresProvider),
          builder: (features) => _Features(registration, car, features),
        ),
      ),
    ],
  );
}

class _Features extends ConsumerStatefulWidget {
  const _Features(this.registration, this.car, this.features);

  final Registration registration;
  final Vehicle car;
  final List<VehicleFeature> features;

  @override
  ConsumerState<_Features> createState() => _FeaturesState();
}

class _FeaturesState extends ConsumerState<_Features> with Saving {
  /// Shown for cars. Vans have more, on the company website.
  static const _shown = {'ADJUSTABLE_SEATS', 'RECLINING_SEATS', 'USB_CHARGING', 'TYPE_C_CHARGING', 'MUSIC_SYSTEM', 'AIRBAGS'};

  late bool _ac = widget.car.airConditioned;
  late final _chosen = {...widget.car.features};
  late String? _gears = widget.car.transmission;
  late final _bags = TextEditingController(text: widget.car.luggagePieces?.toString());
  bool _checked = false;

  @override
  get changes => registrationProvider;

  bool get _bagsFine => RegExp(r'^\d{0,2}$').hasMatch(_bags.text.trim());
  bool get _locked => widget.car.suspended || widget.car.verificationStatus == VehicleVerificationStatus.pending;

  @override
  void dispose() {
    _bags.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() => _checked = true);
    if (!_bagsFine) return;
    final api = ref.read(apiProvider);
    final car = widget.car;
    final bags = int.tryParse(_bags.text.trim());
    final done = await run(() async {
      if (!_locked) {
        final body = VehicleInput.fromJson({
          ...car.input..remove('luggagePieces'),
          'airConditioned': _ac,
          'features': _chosen,
          'transmission': ?_gears,
          'luggagePieces': ?bags,
        });
        await api.vehicles.updateVehicle(id: car.id, body: body);
      }
      await widget.registration.send(api, car);
    });
    if (!done || !mounted) return;
    context.canPop() ? context.pop() : context.go('/share');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final car = widget.car;
    final language = Localizations.localeOf(context).languageCode;
    final sends = widget.registration.toSend(car).isNotEmpty;
    final missing = [for (final part in widget.registration.missing) part.name(texts), if (!car.complete) texts.shareCarPapers];
    return Panel(
      title: '${car.title}, ${car.registrationNumber}',
      children: [
        Column(
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(texts.ownAc),
              value: _ac,
              onChanged: _locked ? null : (on) => setState(() => _ac = on!),
            ),
            for (final feature in widget.features)
              if (_shown.contains(feature.code))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(switch (language) { 'ta' => feature.nameTa, 'si' => feature.nameSi, _ => null } ?? feature.name),
                  value: _chosen.containsKey(feature.id),
                  onChanged: _locked ? null : (on) => setState(() => on! ? _chosen[feature.id] = 'true' : _chosen.remove(feature.id)),
                ),
          ],
        ),
        Choice(
          label: texts.shareGears,
          value: _gears,
          options: {'AUTOMATIC': texts.shareAutomatic, 'MANUAL': texts.shareManual},
          onChanged: _locked ? null : (gears) => setState(() => _gears = gears),
        ),
        Entry(
          _bags,
          label: texts.ownLuggage,
          maxLength: 2,
          keyboard: TextInputType.number,
          enabled: !_locked,
          onChanged: () => setState(() {}),
          error: _checked && !_bagsFine ? texts.errorDigits : null,
        ),
        if (missing.isNotEmpty) Text(texts.shareStillNeeded(missing.join(', '))),
        if (sends || !_locked) FilledButton(onPressed: busy ? null : _finish, child: Text(sends ? texts.sendForCheck : texts.save)),
      ],
    );
  }
}
