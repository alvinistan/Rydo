import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'location.dart';
import 'trips.dart';

/// Before the first trip: what the location is for. The trip can also start without it, because the passengers wait.
class GpsScreen extends ConsumerStatefulWidget {
  const GpsScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<GpsScreen> createState() => _GpsState();
}

class _GpsState extends ConsumerState<GpsScreen> with Saving {
  @override
  get changes => driverTripProvider(widget.id);

  Future<void> _start({required bool ask}) => run(() async {
    if (ask) await ref.read(gpsProvider).ask();
    await ref.read(apiProvider).tripsOfADriver.startDriverTrip(id: widget.id);
    ref.invalidate(driverTripsProvider);
    if (mounted) context.pop();
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.goStart,
      footer: [
        FilledButton(onPressed: busy ? null : () => _start(ask: true), child: Text(texts.gpsAllow)),
        OutlinedButton(onPressed: busy ? null : () => _start(ask: false), child: Text(texts.gpsWithout)),
      ],
      children: [
        const Icon(Icons.location_on, size: 72, color: AppColors.blue),
        Heading(texts.gpsTitle),
        Text(texts.gpsWhy),
        for (final line in [texts.gpsStarts, texts.gpsStops, texts.gpsNever])
          Row(
            spacing: 12,
            children: [const Icon(Icons.check, color: AppColors.greenText), Expanded(child: Text(line))],
          ),
      ],
    );
  }
}
