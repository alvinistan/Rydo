import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

class _Photo extends ConsumerWidget {
  const _Photo(this.path, {required this.label, required this.fit, required this.other});

  final String path;
  final String label;
  final BoxFit fit;

  /// Shown until the photo is there, and where there is none.
  final Widget other;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(pictureProvider('/api/v1/car-sharing/$path')).value) {
    final bytes? => Image.memory(bytes, fit: fit, semanticLabel: label, errorBuilder: (_, _, _) => other),
    null => other,
  };
}

/// One photo at a time, because many people pay for each megabyte.
class CarPhotos extends StatefulWidget {
  const CarPhotos(this.trip, this.car, {super.key});

  final String trip;
  final String car;

  @override
  State<CarPhotos> createState() => _CarPhotosState();
}

class _CarPhotosState extends State<CarPhotos> {
  String _view = 'LEFT';

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    // The front and the back show the number plate, so only somebody who has paid sees them.
    final views = {'LEFT': texts.viewLeft, 'RIGHT': texts.viewRight, 'INSIDE_FRONT': texts.viewInsideFront, 'INSIDE_SEATS': texts.viewInsideSeats};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: AppColors.navy,
            child: SizedBox(
              height: 200,
              child: _Photo(
                'trips/${widget.trip}/photos/$_view',
                label: '${widget.car}: ${views[_view]}',
                fit: BoxFit.contain,
                other: const ExcludeSemantics(child: Icon(Icons.directions_car, size: 88, color: Colors.white)),
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final MapEntry(key: view, value: name) in views.entries)
              ChoiceChip(label: Text(name), selected: view == _view, onSelected: (_) => setState(() => _view = view)),
          ],
        ),
      ],
    );
  }
}

/// "K. Aravinthan" gives KA.
String initials(String name) {
  final words = name.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
  return [if (words.isNotEmpty) words.first, if (words.length > 1) words.last].map((word) => word.characters.first).join();
}

/// The face of the owner for people who are logged in, and the initials for everybody else.
class OwnerFace extends ConsumerWidget {
  const OwnerFace.ofTrip(String id, this.name, {super.key}) : _path = 'trips/$id/owner-photo';

  const OwnerFace.ofBooking(String id, this.name, {super.key}) : _path = 'bookings/$id/photos/OWNER';

  final String name;
  final String _path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final letters = ExcludeSemantics(
      child: ColoredBox(
        color: AppColors.canvas,
        child: Center(child: Text(initials(name), style: const TextStyle(fontWeight: FontWeight.w600), textScaler: TextScaler.noScaling)),
      ),
    );
    return SizedBox.square(
      dimension: 56,
      child: ClipOval(
        child: ref.watch(sessionProvider).value == true
            ? _Photo(_path, label: Texts.of(context).rideOwnerPhoto(name), fit: BoxFit.cover, other: letters)
            : letters,
      ),
    );
  }
}

/// With its number plate, to find the car in the street.
class BookedCarPhoto extends StatelessWidget {
  const BookedCarPhoto(this.booking, this.car, {super.key});

  final String booking;
  final String car;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 220),
    child: _Photo('bookings/$booking/photos/CAR', label: car, fit: BoxFit.contain, other: const SizedBox.shrink()),
  );
}
