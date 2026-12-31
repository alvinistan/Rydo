import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'format.dart';
import 'screens.dart';
import 'theme.dart';

final _placesProvider = FutureProvider.autoDispose.family<List<Place>, String>(
  (ref, words) => ref.watch(apiProvider).places.searchPlaces(q: words),
  retry: (_, _) => null,
);

/// Type a few letters in any language and choose a place. Without letters it shows the main ones.
class PlaceScreen extends ConsumerStatefulWidget {
  const PlaceScreen(this.title, {super.key});

  final String title;

  @override
  ConsumerState<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends ConsumerState<PlaceScreen> {
  Timer? _pause;
  String _words = '';

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  /// Asks the server only when the person stops typing.
  void _typed(String text) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 300), () => setState(() => _words = text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autofocus: true,
                autocorrect: false,
                maxLength: 60,
                onChanged: _typed,
                decoration: InputDecoration(labelText: texts.placeFind, prefixIcon: const Icon(Icons.search), counterText: ''),
              ),
            ),
            Expanded(
              child: Loaded(
                ref.watch(_placesProvider(_words)),
                retry: () => ref.invalidate(_placesProvider(_words)),
                builder: (places) => places.isEmpty
                    ? Padding(padding: const EdgeInsets.all(16), child: Text(texts.placeNoneFound))
                    : ListView.builder(
                        itemCount: places.length,
                        itemBuilder: (context, index) {
                          final place = places[index];
                          return ListTile(
                            leading: Icon(switch (place.type) {
                              PlaceType.airport => Icons.flight,
                              PlaceType.busStand || PlaceType.stop => Icons.directions_bus_outlined,
                              _ => Icons.location_on_outlined,
                            }, color: AppColors.blue),
                            title: Text(format.own(place.nameEn, place.nameTa, place.nameSi), style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(format.own(place.areaEn, place.areaTa, place.areaSi)),
                            onTap: () => Navigator.pop(
                              context,
                              PlaceName(id: place.id, nameEn: place.nameEn, nameTa: place.nameTa, nameSi: place.nameSi),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
