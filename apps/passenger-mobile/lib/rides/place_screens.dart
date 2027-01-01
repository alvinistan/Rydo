import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/search.dart' show address;
import 'data.dart';
import 'parts.dart';
import 'words.dart';

/// What this passenger asked for on one trip.
final _askedProvider = FutureProvider.autoDispose.family<List<CarPlaceRequest>, String>((ref, trip) {
  ref.watch(rideChanges);
  _lookAgain(ref);
  return ref.watch(apiProvider).carSharingPlaces.listMyCarPlaceRequests(id: trip);
}, retry: (_, _) => null);

/// What passengers ask for on a trip of this owner.
final _requestsProvider = FutureProvider.autoDispose.family<List<CarPlaceRequest>, String>((ref, trip) {
  ref.watch(rideChanges);
  _lookAgain(ref);
  return ref.watch(apiProvider).carSharingPlaces.listCarPlaceRequests(id: trip);
}, retry: (_, _) => null);

/// The other side answers at any time.
void _lookAgain(Ref ref) {
  final timer = Timer(const Duration(seconds: 15), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

/// A place from the list, and whether somebody gets on or off there.
class _PlaceChoice extends StatelessWidget {
  const _PlaceChoice({required this.place, required this.pickup, required this.onPlace, required this.onPickup});

  final PlaceName? place;
  final bool pickup;
  final void Function(PlaceName place) onPlace;
  final void Function(bool pickup) onPickup;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final chosen = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(texts.askPlace)));
            if (chosen != null) onPlace(chosen);
          },
          icon: const Icon(Icons.place_outlined),
          label: Text(place == null ? texts.askPlace : Format.of(context).place(place!), textAlign: TextAlign.center),
        ),
        RadioGroup<bool>(
          groupValue: pickup,
          onChanged: (on) => onPickup(on!),
          child: Column(
            children: [
              for (final (on, text) in [(true, texts.askPlaceOn), (false, texts.askPlaceOff)])
                RadioListTile<bool>(contentPadding: EdgeInsets.zero, value: on, title: Text(text)),
            ],
          ),
        ),
      ],
    );
  }
}

/// A passenger asks the owner to stop at another place. When the owner agrees, it is a stop like the others.
class AskPlaceScreen extends ConsumerStatefulWidget {
  const AskPlaceScreen(this.trip, this.query, {super.key});

  final String trip;
  final Map<String, String> query;

  @override
  ConsumerState<AskPlaceScreen> createState() => _AskPlaceScreenState();
}

class _AskPlaceScreenState extends ConsumerState<AskPlaceScreen> with Saving {
  PlaceName? _place;
  bool _pickup = true;

  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  Future<void> _ask() async {
    final asked = await run(
      () => ref.read(apiProvider).carSharingPlaces.askForCarPlace(id: widget.trip, body: NewCarPlaceRequest(placeId: _place!.id, pickup: _pickup)),
    );
    if (asked && mounted) setState(() => _place = null);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final detail = ref.watch(carOfferProvider(widget.trip));
    final asked = _askedProvider(widget.trip);
    return StepScaffold(
      title: texts.askPlaceLink,
      children: [
        Loaded(
          detail,
          retry: () => ref.invalidate(carOfferProvider(widget.trip)),
          explain: rideErrorText,
          builder: (detail) => Panel(
            children: [
              Text(texts.askPlaceHelp('${detail.detourKm}')),
              _PlaceChoice(
                place: _place,
                pickup: _pickup,
                onPlace: (place) => setState(() => _place = place),
                onPickup: (pickup) => setState(() => _pickup = pickup),
              ),
              FilledButton(onPressed: busy || _place == null ? null : _ask, child: Text(texts.askPlaceSend)),
            ],
          ),
        ),
        Loaded(
          ref.watch(asked),
          retry: () => ref.invalidate(asked),
          explain: rideErrorText,
          builder: (requests) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [for (final request in requests) _request(texts, request)],
          ),
        ),
      ],
    );
  }

  Widget _request(Texts texts, CarPlaceRequest request) => Panel(
    title: Format.of(context).place(request.place),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: switch (request.status) {
          CarPlaceRequestStatus.sent => Pill(texts.askPlaceSent, AppColors.muted),
          CarPlaceRequestStatus.accepted => Pill(texts.askPlaceYes, AppColors.greenText),
          CarPlaceRequestStatus.refused => Pill(texts.askPlaceNo, AppColors.danger),
        },
      ),
      Text(request.pickup ? texts.askPlaceOn : texts.askPlaceOff),
      Note(texts.askPlaceMore('${request.extraKm}', '${request.extraMinutes}')),
      if (request.stopId case final stop?)
        FilledButton(
          onPressed: () => context.go(address('/cars/${widget.trip}', {...widget.query, request.pickup ? 'on' : 'off': stop})),
          child: Text(texts.askPlaceUse, textAlign: TextAlign.center),
        ),
    ],
  );
}

/// What passengers ask for, and a stop that the owner adds without being asked.
class RidePlaces extends ConsumerStatefulWidget {
  const RidePlaces(this.ride, {super.key});

  final CarTrip ride;

  @override
  ConsumerState<RidePlaces> createState() => _RidePlacesState();
}

class _RidePlacesState extends ConsumerState<RidePlaces> with Saving {
  bool _adding = false;
  PlaceName? _place;
  bool _pickup = true;

  @override
  get changes => rideChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  CarSharingPlacesClient get _places => ref.read(apiProvider).carSharingPlaces;

  Future<void> _add() async {
    final added = await run(() => _places.addCarStop(id: widget.ride.id, body: NewCarStop(placeId: _place!.id, pickup: _pickup, dropoff: !_pickup)));
    if (added && mounted) {
      setState(() {
        _place = null;
        _adding = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final id = widget.ride.id;
    final open = [...?ref.watch(_requestsProvider(id)).value?.where((request) => request.status == CarPlaceRequestStatus.sent)];
    return Panel(
      title: open.isEmpty ? texts.askPlaceAdd : texts.askPlaceOwner,
      children: [
        for (final request in open) ...[
          Text(Format.of(context).place(request.place), style: const TextStyle(fontWeight: FontWeight.w600)),
          Text((request.pickup ? texts.askPlaceWhoOn : texts.askPlaceWhoOff)(request.name ?? texts.offerSomebody)),
          Note(texts.askPlaceMore('${request.extraKm}', '${request.extraMinutes}')),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: OutlinedButton(onPressed: busy ? null : () => run(() => _places.refuseCarPlace(id: id, asked: request.id)), child: Text(texts.no)),
              ),
              Expanded(
                child: FilledButton(onPressed: busy ? null : () => run(() => _places.acceptCarPlace(id: id, asked: request.id)), child: Text(texts.yes)),
              ),
            ],
          ),
          const Divider(height: 1),
        ],
        Note(texts.askPlaceTimes),
        if (_adding) ...[
          _PlaceChoice(
            place: _place,
            pickup: _pickup,
            onPlace: (place) => setState(() => _place = place),
            onPickup: (pickup) => setState(() => _pickup = pickup),
          ),
          FilledButton(onPressed: busy || _place == null ? null : _add, child: Text(texts.askPlaceAdd)),
        ] else
          OutlinedButton(onPressed: () => setState(() => _adding = true), child: Text(texts.askPlaceAdd)),
      ],
    );
  }
}
