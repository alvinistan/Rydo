import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'missing_model.dart';
import 'parts.dart';
import 'registration.dart';

/// Step 3 for a car that is not saved yet.
class NewCarScreen extends ConsumerWidget {
  const NewCarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return ShareScaffold(
      title: texts.shareYourCar,
      step: 3,
      children: [
        Panel(title: texts.ownVehicleDetails, children: [VehicleForm(changes: registrationProvider, countsDriver: true, onDone: (id) => context.pushReplacement('/share/cars/$id'))]),
        const MissingModel(),
        Text(texts.shareMoreCars, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

/// Step 3: details, papers and photos of one car.
class CarScreen extends ConsumerWidget {
  const CarScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).shareYourCar,
    step: 3,
    children: [LoadedCar(id, builder: (_, car) => _Car(car, key: ValueKey(car.id)))],
  );
}

/// A car that was just added is not in the old list, which stays while the new one loads.
class LoadedCar extends ConsumerWidget {
  const LoadedCar(this.id, {super.key, required this.builder});

  final String id;
  final Widget Function(Registration registration, Vehicle car) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final value = ref.watch(registrationProvider);
    return Loaded(
      value,
      retry: () => ref.invalidate(registrationProvider),
      builder: (registration) => switch (registration.car(id)) {
        final car? => builder(registration, car),
        null when value.isLoading => Center(child: CircularProgressIndicator(semanticsLabel: texts.loading)),
        null => Text(texts.notFoundTitle),
      },
    );
  }
}

class _Car extends StatefulWidget {
  const _Car(this.car, {super.key});

  final Vehicle car;

  @override
  State<_Car> createState() => _CarState();
}

class _CarState extends State<_Car> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final car = widget.car;
    final open = car.open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (car.message case final message?) AdminMessage(message),
        Panel(
          title: '${car.title}, ${car.registrationNumber}',
          children: _editing && open
              ? [VehicleForm(vehicle: car, changes: registrationProvider, countsDriver: true, onDone: (_) => setState(() => _editing = false))]
              : [
                  Fact(texts.ownYear, '${car.manufactureYear}'),
                  Fact(texts.shareSeats, '${car.declaredSeats + 1}'),
                  if (open) OutlinedButton(onPressed: () => setState(() => _editing = true), child: Text(texts.ownEdit)),
                ],
        ),
        VehiclePapersPanel(car, changes: registrationProvider),
        VehiclePhotosPanel(car, changes: registrationProvider),
        if (!car.suspended) NextButton(texts.shareNextFeatures, '/share/cars/${car.id}/features'),
      ],
    );
  }
}
