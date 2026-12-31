import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'trips.dart';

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
  Widget build(BuildContext context) => LocationQuestion(why: Texts.of(context).gpsWhy, start: busy ? null : _start);
}
