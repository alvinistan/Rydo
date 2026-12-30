import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

const _bold = TextStyle(fontWeight: FontWeight.w600);

/// A step of a booking: a title, what belongs to it, and the button to go on at the bottom.
class StepScaffold extends StatelessWidget {
  const StepScaffold({super.key, required this.title, this.subtitle, this.top, required this.children, this.footer, this.background});

  final String title;
  final String? subtitle;

  /// Stays in view above the content.
  final Widget? top;
  final List<Widget> children;
  final List<Widget>? footer;
  final Color? background;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background,
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, overflow: TextOverflow.ellipsis),
          if (subtitle case final subtitle?)
            Text(subtitle, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Colors.white70)),
        ],
      ),
    ),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?top,
          Expanded(
            // Not a lazy list: a form that scrolls away must keep what was typed.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
            ),
          ),
          if (footer case final footer?)
            DecoratedBox(
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: footer),
              ),
            ),
        ],
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
  );
}

/// A name and its value on one line, or on two when they are long.
class Line extends StatelessWidget {
  const Line(this.name, this.value, {super.key, this.big = false});

  final String name;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    children: [
      Text(name, style: big ? _bold : const TextStyle(color: AppColors.muted)),
      Text(value, style: _bold.copyWith(fontSize: big ? 18 : null)),
    ],
  );
}

/// Where and when the passenger gets on and off.
class RouteLines extends StatelessWidget {
  const RouteLines({super.key, required this.from, required this.leaves, required this.to, required this.arrives});

  RouteLines.booking(Booking booking, {super.key})
    : from = booking.pickup.place,
      leaves = booking.pickup.at,
      to = booking.dropoff.place,
      arrives = booking.dropoff.at;

  RouteLines.stops(TripStop on, TripStop off, {super.key}) : from = on.place, leaves = on.at, to = off.place, arrives = off.at;

  final PlaceName from;
  final DateTime leaves;
  final PlaceName to;
  final DateTime arrives;

  @override
  Widget build(BuildContext context) {
    final format = Format.of(context);
    final sameDay = DateUtils.isSameDay(Format.there(leaves), Format.there(arrives));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _stop(Icons.trip_origin, format.place(from), format.dayTime(leaves)),
        _stop(Icons.location_on, format.place(to), sameDay ? format.time(arrives) : format.dayTime(arrives)),
      ],
    );
  }

  Widget _stop(IconData icon, String place, String time) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Icon(icon, size: 20, color: AppColors.blue),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(place, style: _bold),
            Text(time, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    ],
  );
}

/// A small coloured word, such as "Verified".
class Pill extends StatelessWidget {
  const Pill(this.text, this.colour, {super.key});

  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: colour.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Text(text, style: _bold.copyWith(color: colour)),
    ),
  );
}

/// One large choice of several, with a mark that is not only a colour.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({super.key, required this.title, required this.detail, required this.chosen, required this.onTap});

  final String title;
  final String detail;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: chosen,
    inMutuallyExclusiveGroup: true,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: chosen ? AppColors.blue : AppColors.line, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Icon(chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: chosen ? AppColors.blue : AppColors.muted),
        title: Text(title, style: _bold),
        subtitle: Text(detail),
      ),
    ),
  );
}

/// The rule for the price and for cancelling, with the numbers of this trip.
class CancelTerms extends StatelessWidget {
  const CancelTerms(this.hours, this.percent, {super.key});

  final int hours;
  final num percent;

  @override
  Widget build(BuildContext context) =>
      Text(Texts.of(context).tripCancelTerms('$hours', '$percent'), style: const TextStyle(color: AppColors.muted));
}

/// Marks one attempt to book, so that the server can tell a repeated request from a new one.
String newKey() {
  final random = Random.secure();
  return [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

/// Asks for a login where it is needed. The person comes back to the same place.
Future<bool> isLoggedIn(BuildContext context, WidgetRef ref) async {
  if (await ref.read(sessionProvider.future)) return true;
  if (!context.mounted) return false;
  await context.push('/login');
  return context.mounted && ref.read(sessionProvider).value == true;
}

/// Pages with own bookings. Someone who is not logged in finds the way to the login.
class MembersOnly extends ConsumerWidget {
  const MembersOnly({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).value ?? true) return child;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: FilledButton(onPressed: () => context.push('/login'), child: Text(Texts.of(context).signInOrRegister)),
      ),
    );
  }
}

/// A number that goes up and down with two buttons.
class Counter extends StatelessWidget {
  const Counter(this.icon, this.name, this.value, this.least, this.most, this.onChanged, {super.key});

  final IconData icon;
  final String name;
  final int value;
  final int least;
  final int most;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
    child: Row(
      spacing: 16,
      children: [
        Icon(icon, color: AppColors.muted),
        Expanded(child: Text(name)),
        IconButton(
          tooltip: '$name: ${value - 1}',
          onPressed: value > least ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Semantics(
          liveRegion: true,
          child: Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          tooltip: '$name: ${value + 1}',
          onPressed: value < most ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    ),
  );
}
