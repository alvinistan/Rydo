import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/parts.dart';
import '../seats/place_screen.dart';
import '../seats/search.dart';
import '../share/parts.dart';

/// Tells the owners what is needed. They answer with a price.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen(this.start, {super.key});

  final Search start;

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> with Saving {
  static const _soonest = Duration(hours: 3);
  static const _any = '';

  PlaceName? _from;
  PlaceName? _to;
  late DateTime _day = widget.start.day;
  TimeOfDay? _time;
  late int _people = widget.start.people;
  int _bags = 0;
  String _size = _any;
  bool _air = true;
  final _note = TextEditingController();
  bool _checked = false;

  @override
  get changes => hireRequestsProvider;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  PlaceName? _place(PlaceName? chosen, String start) => chosen ?? (start.isEmpty ? null : ref.watch(placeProvider(start)).value);

  DateTime? get _leaves => _time == null ? null : Format.moment(_day, _time!);

  bool get _wrongTime => _leaves?.isBefore(DateTime.now().add(_soonest)) ?? true;

  Future<void> _choosePlace(String title, void Function(PlaceName place) save) async {
    final place = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(title)));
    if (place != null && mounted) setState(() => save(place));
  }

  Future<void> _chooseDay() async {
    final today = Format.today();
    final day = await showDatePicker(context: context, initialDate: _day, firstDate: today, lastDate: today.add(const Duration(days: 180)));
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _chooseTime() async {
    final time = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 8, minute: 0));
    if (time != null && mounted) setState(() => _time = time);
  }

  Future<void> _send(PlaceName? from, PlaceName? to) async {
    setState(() => _checked = true);
    if (from == null || to == null || from.id == to.id || _wrongTime) return;
    late HireRequest request;
    final note = _note.text.trim();
    final sent = await run(
      () async => request = await ref.read(apiProvider).fullVanHire.askForVan(
        body: HireRequestInput(
          fromId: from.id,
          toId: to.id,
          departsAt: _leaves!,
          passengers: _people,
          largeBags: _bags,
          categoryId: _size == _any ? null : _size,
          airConditioned: _air,
          note: note.isEmpty ? null : note,
        ),
      ),
    );
    if (sent && mounted) context.pushReplacement('/hire/${request.id}');
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final from = _place(_from, widget.start.from);
    final to = _place(_to, widget.start.to);
    String name(PlaceName? place) => place == null ? texts.placeFind : format.place(place);
    return StepScaffold(
      title: texts.hireAskTitle,
      footer: [
        FilledButton(onPressed: busy ? null : () => _send(from, to), child: Text(texts.hireSend)),
        Text(texts.hireFree, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
      ],
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _row(Icons.trip_origin, texts.goFrom, name(from), () => _choosePlace(texts.goFrom, (place) => _from = place)),
              const Divider(height: 1),
              _row(Icons.location_on_outlined, texts.goTo, name(to), () => _choosePlace(texts.goTo, (place) => _to = place)),
              const Divider(height: 1),
              _row(Icons.calendar_today_outlined, texts.goDate, format.day(_day), _chooseDay),
              const Divider(height: 1),
              _row(Icons.schedule, texts.hireTime, _time?.format(context) ?? texts.ownChoose, _chooseTime),
              const Divider(height: 1),
              Counter(Icons.person_outline, texts.goPassengers, _people, 1, 100, (n) => setState(() => _people = n)),
              const Divider(height: 1),
              Counter(Icons.luggage_outlined, texts.hireBags, _bags, 0, 100, (n) => setState(() => _bags = n)),
            ],
          ),
        ),
        if (_checked && (from == null || to == null || from.id == to.id)) _problem(texts.goPlaces),
        if (_checked && _wrongTime) _problem(texts.errorHireTime),
        Loaded(
          ref.watch(catalogueProvider),
          retry: () => ref.invalidate(catalogueProvider),
          builder: (catalogue) => Choice(
            label: texts.hireSize,
            value: _size,
            options: {
              _any: texts.hireAnySize,
              for (final size in catalogue.sizes)
                size.id: '${format.own(size.name, size.nameTa, size.nameSi)}, ${size.minPassengerSeats}–${size.maxPassengerSeats}',
            },
            onChanged: (size) => setState(() => _size = size ?? _any),
          ),
        ),
        SwitchListTile(
          value: _air,
          onChanged: (air) => setState(() => _air = air),
          contentPadding: EdgeInsets.zero,
          title: Text(texts.hireAc, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        TextField(
          controller: _note,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: texts.hireNote, alignLabelWithHint: true, counterText: ''),
        ),
      ],
    );
  }

  Widget _problem(String text) => Semantics(liveRegion: true, child: Text(text, style: const TextStyle(color: AppColors.danger)));

  Widget _row(IconData icon, String name, String value, VoidCallback onTap) => ListTile(
    leading: Icon(icon, color: AppColors.muted),
    title: Text(name, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
    subtitle: Text(value, style: const TextStyle(fontSize: 16, color: AppColors.navy, fontWeight: FontWeight.w600)),
    onTap: onTap,
  );
}
