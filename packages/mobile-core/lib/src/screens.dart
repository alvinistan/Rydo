import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'errors.dart';
import 'format.dart';
import 'papers.dart';
import 'theme.dart';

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
      child: Text(text, style: _bold.copyWith(color: colour == AppColors.blue ? AppColors.blueText : colour)),
    ),
  );
}

/// Shows the value once it is loaded. While it loads again, the old one stays, so that nothing typed is lost.
class Loaded<T> extends StatelessWidget {
  const Loaded(this.value, {super.key, required this.retry, required this.builder, this.explain = errorText});

  final AsyncValue<T> value;
  final VoidCallback retry;
  final Widget Function(T value) builder;
  final String Function(Texts texts, Object error) explain;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return switch (value) {
      AsyncValue(:final value?) => builder(value),
      AsyncError(:final error) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(explain(texts, error), textAlign: TextAlign.center),
            OutlinedButton(onPressed: retry, child: Text(texts.tryAgain)),
          ],
        ),
      ),
      _ => Center(child: CircularProgressIndicator(semanticsLabel: texts.loading)),
    };
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, this.title, this.state, required this.children});

  final String? title;
  final StateLabel? state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            if (title case final title?)
              if (state case final state?) StateRow(Text(title, style: titles), state) else Text(title, style: titles),
            ...children,
          ],
        ),
      ),
    );
  }
}
