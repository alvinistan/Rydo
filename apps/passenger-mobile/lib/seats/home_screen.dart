import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart';
import 'place_screen.dart';
import 'search.dart';

enum _Service { seats, van, car }

class PassengerHome extends ConsumerStatefulWidget {
  const PassengerHome({super.key});

  @override
  ConsumerState<PassengerHome> createState() => _PassengerHomeState();
}

class _PassengerHomeState extends ConsumerState<PassengerHome> {
  _Service _service = _Service.seats;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final brand = ref.watch(configProvider).value?.brandName;
    String name(_Service service) => switch (service) {
      _Service.seats => texts.goSeats,
      _Service.van => texts.goVan,
      _Service.car => texts.goCar,
    };
    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/logo.png', package: 'mobile_core', height: 36, semanticLabel: brand, excludeFromSemantics: brand == null),
        actions: const [LanguageMenu()],
      ),
      bottomNavigationBar: const PassengerNavigation(0),
      body: ListView(
        children: [
          ColoredBox(
            color: AppColors.navy,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      texts.goHeading,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        for (final (service, icon) in [
                          (_Service.seats, Icons.airline_seat_recline_normal),
                          (_Service.van, Icons.airport_shuttle),
                          (_Service.car, Icons.directions_car),
                        ])
                          Expanded(
                            child: _ServiceButton(
                              name(service),
                              icon,
                              chosen: _service == service,
                              onTap: () => setState(() => _service = service),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                // Not removed for another service, so that nothing chosen is lost.
                Offstage(offstage: _service != _Service.seats, child: const SearchForm()),
                if (_service != _Service.seats)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          Heading(texts.goSoon(name(_service))),
                          Text(texts.goSoonHelp),
                          if (_service == _Service.car) OutlinedButton(onPressed: () => context.push('/share'), child: Text(texts.shareCar)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceButton extends StatelessWidget {
  const _ServiceButton(this.name, this.icon, {required this.chosen, required this.onTap});

  final String name;
  final IconData icon;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colour = chosen ? AppColors.navy : Colors.white;
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: chosen ? Colors.white : const Color(0xFF1F3557),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                Icon(icon, color: colour),
                Text(name, textAlign: TextAlign.center, style: TextStyle(color: colour, fontWeight: FontWeight.w600, height: 1.25)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SearchForm extends StatefulWidget {
  const SearchForm({super.key});

  @override
  State<SearchForm> createState() => _SearchFormState();
}

class _SearchFormState extends State<SearchForm> {
  PlaceName? _from;
  PlaceName? _to;
  DateTime? _day;
  int _people = 1;
  bool _checked = false;

  DateTime get _date {
    final today = Format.today();
    return _day == null || _day!.isBefore(today) ? today : _day!;
  }

  bool get _wrong => _from == null || _to == null || _from!.id == _to!.id;

  void _find({bool daily = false}) {
    setState(() => _checked = true);
    if (_wrong) return;
    final search = Search(from: _from!.id, to: _to!.id, day: _date, people: _people);
    context.push(address('/trips', {...search.query, if (daily) 'daily': '1'}));
  }

  Future<void> _choosePlace(String title, void Function(PlaceName place) save) async {
    final place = await Navigator.of(context).push<PlaceName>(MaterialPageRoute(builder: (_) => PlaceScreen(title)));
    if (place != null && mounted) setState(() => save(place));
  }

  Future<void> _chooseDay() async {
    final today = Format.today();
    final day = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    String place(PlaceName? place) => place == null ? texts.placeFind : format.place(place);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _row(Icons.trip_origin, texts.goFrom, place(_from), () => _choosePlace(texts.goFrom, (place) => _from = place)),
              const Divider(height: 1),
              _row(Icons.location_on_outlined, texts.goTo, place(_to), () => _choosePlace(texts.goTo, (place) => _to = place)),
              const Divider(height: 1),
              _row(Icons.calendar_today_outlined, texts.goDate, format.day(_date), _chooseDay),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Row(
                  spacing: 16,
                  children: [
                    const Icon(Icons.person_outline, color: AppColors.muted),
                    Expanded(child: Text(texts.goPassengers)),
                    IconButton(
                      tooltip: '${texts.goPassengers}: ${_people - 1}',
                      onPressed: _people > 1 ? () => setState(() => _people--) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text('$_people', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                    ),
                    IconButton(
                      tooltip: '${texts.goPassengers}: ${_people + 1}',
                      onPressed: _people < Search.mostPeople ? () => setState(() => _people++) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_checked && _wrong)
          Semantics(liveRegion: true, child: Text(texts.goPlaces, style: const TextStyle(color: AppColors.danger))),
        FilledButton.icon(onPressed: _find, icon: const Icon(Icons.search), label: Text(texts.goFind)),
        OutlinedButton.icon(
          onPressed: () => _find(daily: true),
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(texts.goDaily),
        ),
      ],
    );
  }

  Widget _row(IconData icon, String name, String value, VoidCallback onTap) => ListTile(
    leading: Icon(icon, color: AppColors.muted),
    title: Text(name, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
    subtitle: Text(value, style: const TextStyle(fontSize: 16, color: AppColors.navy, fontWeight: FontWeight.w600)),
    onTap: onTap,
  );
}

/// The main places of the app. Notifications get their place here when there are any.
class PassengerNavigation extends StatelessWidget {
  const PassengerNavigation(this.current, {super.key});

  static const _paths = ['/', '/my-trips', '/account'];

  final int current;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return NavigationBar(
      selectedIndex: current,
      backgroundColor: Colors.white,
      onDestinationSelected: (index) {
        if (index == current) return;
        if (index == 0) return context.go('/');
        context.push(_paths[index]);
      },
      destinations: [
        NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: texts.home),
        NavigationDestination(icon: const Icon(Icons.confirmation_number_outlined), selectedIcon: const Icon(Icons.confirmation_number), label: texts.mineTitle),
        NavigationDestination(icon: const Icon(Icons.person_outline), label: texts.account),
      ],
    );
  }
}
