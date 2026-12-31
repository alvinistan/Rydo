import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The outline of Sri Lanka, in the units of [_project]. The websites have the same one in sri-lanka.ts.
const _outline =
    'M451 562L453 584L431 658L406 694L342 739L318 747L315 744L312 750L300 756L258 766L250 772L240 773L221 788L209 788L196 795L186 791L171 792L167 786L147 786L120 775L98 753L86 727L72 686L75 684L73 673L52 619L49 602L52 578L42 544L44 539L49 555L52 547L45 538L35 459L38 459L40 448L19 360L19 336L35 310L29 324L35 328L29 339L25 358L30 369L26 377L32 382L46 379L38 365L45 353L41 334L54 272L63 265L69 232L65 220L63 192L89 175L100 141L103 120L92 113L90 102L118 85L111 76L90 61L125 73L133 79L132 87L136 89L164 80L201 91L173 74L152 74L138 62L116 50L114 55L118 63L98 51L106 59L97 56L69 41L61 26L77 15L103 16L105 25L123 29L146 54L167 65L143 45L128 29L107 20L110 15L128 15L160 57L227 108L237 121L225 118L236 130L240 132L238 126L242 126L254 151L246 149L245 152L252 155L253 159L257 157L261 168L269 176L266 180L253 172L264 187L260 191L267 193L273 184L287 204L296 210L300 220L307 225L312 240L316 239L323 250L318 258L322 257L327 271L322 272L319 265L319 279L309 273L304 280L311 276L320 286L333 287L336 285L334 280L344 277L350 284L354 307L347 299L348 308L356 312L366 354L363 359L357 342L356 353L364 361L369 357L380 380L383 377L384 383L388 380L388 388L395 397L391 402L394 409L398 414L403 413L418 434L419 438L414 439L401 428L395 435L408 435L418 450L418 455L419 451L426 455L430 466L427 479L432 486L430 489L435 487L437 498L441 485L447 498L452 515L451 562ZM424 448L421 432L437 460L440 482L437 484L435 482L433 461L424 448ZM23 165L20 160L31 159L56 169L63 176L50 172L61 185L57 185L40 170L23 165ZM26 80L23 83L13 82L12 69L15 73L24 75L26 80ZM59 57L48 40L52 29L56 28L58 29L60 44L65 44L66 49L75 55L59 57Z';

Offset _project(double latitude, double longitude) => Offset((longitude - 79.6) * 198.1, (9.9 - latitude) * 200);

final _island = () {
  final path = Path();
  for (final part in RegExp(r'([MLZ])([^MLZ]*)').allMatches(_outline)) {
    if (part[1] == 'Z') {
      path.close();
      continue;
    }
    final [x, y] = [for (final number in part[2]!.trim().split(' ')) double.parse(number)];
    part[1] == 'M' ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path;
}();

typedef MapPlace = ({double latitude, double longitude});

class MapStop {
  const MapStop(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;
}

/// The route drawn on the island. It needs no map provider, and shows the way between the stops and not the exact road.
class RouteMap extends StatelessWidget {
  const RouteMap({super.key, required this.stops, this.at, required this.label});

  final List<MapStop> stops;
  final MapPlace? at;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _RoutePainter(stops, at, DefaultTextStyle.of(context).style.fontFamily))),
    ),
  );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.stops, this.at, this.font);

  final List<MapStop> stops;
  final MapPlace? at;
  final String? font;

  /// How many stops lie behind a vehicle that is on the line from one of them to the next.
  static int _passed(List<Offset> stops, Offset at) {
    var best = double.infinity;
    var count = 1;
    for (var i = 0; i + 1 < stops.length; i++) {
      final way = stops[i + 1] - stops[i];
      final gone = at - stops[i];
      final part = way.distanceSquared == 0 ? 0.0 : ((gone.dx * way.dx + gone.dy * way.dy) / way.distanceSquared).clamp(0.0, 1.0);
      final off = (gone - way * part).distance;
      if (off < best) {
        best = off;
        count = i + 1;
      }
    }
    return count;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFD6E4F7));
    final points = [for (final stop in stops) _project(stop.latitude, stop.longitude)];
    final van = switch (at) {
      final at? => _project(at.latitude, at.longitude),
      null => null,
    };
    if (points.isEmpty) return;
    final all = [...points, ?van];
    final xs = all.map((point) => point.dx);
    final ys = all.map((point) => point.dy);
    final (left, right, top, bottom) = (xs.reduce(min), xs.reduce(max), ys.reduce(min), ys.reduce(max));
    // Room around the route, and never so near that nobody sees where on the island it is.
    final width = [220.0, (right - left) * 1.5, (bottom - top) * 1.3].reduce(max);
    final scale = size.width / width;
    final corner = Offset((left + right - width) / 2, (top + bottom - width) / 2);
    Offset screen(Offset point) => (point - corner) * scale;

    canvas
      ..save()
      ..scale(scale)
      ..translate(-corner.dx, -corner.dy)
      ..drawPath(_island, Paint()..color = Colors.white)
      ..restore();

    final line = Paint()
      ..color = AppColors.blue
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final behind = van == null ? 0 : _passed(points, van);
    final ahead = [?van, ...points.skip(behind)].map(screen).toList();
    for (var i = 0; i + 1 < ahead.length; i++) {
      final way = ahead[i + 1] - ahead[i];
      for (var gone = 0.0; gone < way.distance; gone += 10) {
        canvas.drawCircle(ahead[i] + way / way.distance * gone, 2, Paint()..color = AppColors.blue);
      }
    }
    if (van != null) canvas.drawPath(Path()..addPolygon([...points.take(behind), van].map(screen).toList(), false), line..strokeWidth = 6);

    for (final point in points.map(screen)) {
      canvas
        ..drawCircle(point, 7, Paint()..color = AppColors.navy)
        ..drawCircle(point, 4, Paint()..color = Colors.white);
    }
    // The two ends first. Names that would lie on top of others are left out.
    final taken = <Rect>[];
    for (final i in {points.length - 1, 0, for (var i = 1; i < points.length - 1; i++) i}) {
      final text = TextPainter(
        text: TextSpan(
          text: stops[i].name,
          style: TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.navy),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width * 0.45);
      final point = screen(points[i]);
      final place = Offset(point.dx < size.width * 0.55 ? point.dx + 13 : point.dx - 13 - text.width, point.dy - text.height / 2);
      final area = place & text.size;
      if (!taken.any(area.overlaps)) {
        taken.add(area);
        text.paint(canvas, place);
      }
      text.dispose();
    }
    if (van != null) {
      final point = screen(van);
      canvas
        ..drawCircle(point, 20, Paint()..color = AppColors.blue.withValues(alpha: 0.22))
        ..drawCircle(point, 12, Paint()..color = Colors.white)
        ..drawCircle(point, 9, Paint()..color = AppColors.blue);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.at != at || old.stops != stops;
}
