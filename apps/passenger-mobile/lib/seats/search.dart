import 'package:mobile_core/mobile_core.dart';

/// What the passenger looks for. It travels in the address of each screen.
class Search {
  const Search({required this.from, required this.to, required this.day, required this.people});

  factory Search.read(Map<String, String> query) {
    final today = Format.today();
    final day = DateTime.tryParse(query['date'] ?? '');
    final people = int.tryParse(query['people'] ?? '') ?? 1;
    return Search(
      from: query['from'] ?? '',
      to: query['to'] ?? '',
      day: day == null || day.isBefore(today) ? today : day,
      people: people.clamp(1, mostPeople),
    );
  }

  static const mostPeople = 20;

  final String from;
  final String to;
  final DateTime day;
  final int people;

  Map<String, String> get query => {'from': from, 'to': to, 'date': Format.isoDay(day), 'people': '$people'};

  @override
  bool operator ==(Object other) =>
      other is Search && other.from == from && other.to == to && other.day == day && other.people == people;

  @override
  int get hashCode => Object.hash(from, to, day, people);
}

/// The address of a screen with what the passenger has chosen so far.
String address(String path, Map<String, String> query) => Uri(path: path, queryParameters: query.isEmpty ? null : query).toString();

enum PartOfDay { morning, afternoon, evening }

PartOfDay partOfDay(DateTime moment) => switch (Format.there(moment).hour) {
  < 12 => PartOfDay.morning,
  < 17 => PartOfDay.afternoon,
  _ => PartOfDay.evening,
};

bool isHighRoof(TripOffer offer) => (offer.roofType ?? '').toLowerCase().contains('high');

/// Within one group any choice is enough. Every comfort that was chosen must be there.
class Filters {
  final products = <TripOfferProduct>{};
  final air = <bool>{};
  final times = <PartOfDay>{};
  final sizes = <String>{};
  final brands = <String>{};
  final comforts = <String>{};
  bool highRoof = false;
  num? lowest;
  num? highest;

  Filters copy() => Filters()
    ..products.addAll(products)
    ..air.addAll(air)
    ..times.addAll(times)
    ..sizes.addAll(sizes)
    ..brands.addAll(brands)
    ..comforts.addAll(comforts)
    ..highRoof = highRoof
    ..lowest = lowest
    ..highest = highest;

  static bool _any<T>(Set<T> chosen, T value) => chosen.isEmpty || chosen.contains(value);

  bool fits(TripOffer offer) =>
      _any(products, offer.product) &&
      _any(air, offer.airConditioned) &&
      _any(times, partOfDay(offer.pickup.at)) &&
      _any(sizes, offer.categoryId) &&
      _any(brands, offer.brand) &&
      comforts.every(offer.features.contains) &&
      (!highRoof || isHighRoof(offer)) &&
      (lowest == null || offer.seatPrice! >= lowest!) &&
      (highest == null || offer.seatPrice! <= highest!);
}

/// Adds the value, or takes it away when it is there.
void toggle<T>(Set<T> chosen, T value) => chosen.remove(value) || chosen.add(value);

/// Adds or removes a seat. With all seats chosen, a new one takes the place of the oldest.
List<int> pick(List<int> chosen, int seat, int people) {
  if (chosen.contains(seat)) return [...chosen]..remove(seat);
  final all = [...chosen, seat];
  return all.sublist(all.length > people ? all.length - people : 0);
}
