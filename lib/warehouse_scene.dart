part of 'warehouse.dart';

// Coordinates are (across the aisle, away from the door, above ground).

/// Aisle x=0 always lies between columns, even for odd or ragged rows.
/// Positions are stored in the same insertion order as the rack directory.
class RackLayout {
  final positions = <String, Offset>{};
  final notes = <String, String>{};
  final occupied = <String, Set<(int, int)>>{};
  late final double width, depth;
  double get entrance => -(depth - 1) / 2;
  RackLayout(List<RecordMap> racks, [List<RecordMap> products = const []]) {
    final groups = <String, List<String>>{};
    for (final item in racks) {
      final String id = item['code'];
      final String row = item['rowCode'];
      (groups[row] ??= []).add(id);
      notes[id] = [item['rowNote'], item['note']]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toSet()
          .join(' · ');
    }
    final longest = groups.values.fold<int>(
      1,
      (count, row) => math.max(count, row.length),
    );
    final columns = longest.isEven ? longest : longest + 1;
    width = 6.0 * columns + 1;
    depth = math.max(1, groups.length) * 7.0 + 4;
    for (final (row, group) in groups.values.indexed) {
      for (final (col, id) in group.indexed) {
        positions[id] = Offset(
          (col - (columns - 1) * .5) * 6,
          (row - (groups.length - 1) * .5) * 7,
        );
      }
    }
    for (final p in products) {
      final level = p['level'], bin = p['bin'];
      if (level is int && bin is int) {
        (occupied[p['shelf']] ??= {}).add((level, bin));
      }
    }
  }

  List<Offset> route(String? from, String destination) {
    final a = positions[from], b = positions[destination];
    if (b == null) return [];
    final start = a == null ? Offset(0, entrance) : a - const Offset(0, 2.3);
    final end = b - const Offset(0, 2.3);
    return [
      start,
      if (start.dy != end.dy) ...[Offset(0, start.dy), Offset(0, end.dy)],
      end,
    ];
  }
}

final _defaultRacks = [
  for (final row in ['A', 'B', 'C'])
    for (int i = 1; i <= 4; i++)
      <String, dynamic>{'code': '$row-0$i', 'rowCode': row},
];
final _defaultLayout = RackLayout(_defaultRacks);
List<Offset> aisleRoute(String? from, String destination) =>
    _defaultLayout.route(from, destination);

class _Scene extends CustomPainter {
  _Scene(
    this.yaw,
    this.pitch,
    this.zoom,
    this.pan,
    this.rack,
    this.product,
    this.previous,
    this.close,
    this.hits,
    this.layout, {
    this.fitRack = false,
  });
  final bool fitRack;
  final double yaw, pitch, zoom;
  final Offset pan;
  final String? rack, previous;
  final RecordMap? product;
  final bool close;
  final Map<String, Path> hits;
  final RackLayout layout;
  Map<String, Offset> get _racks => layout.positions;

  late final c = math.cos(yaw),
      s = math.sin(yaw),
      sp = math.sin(pitch),
      cp = math.cos(pitch);
  late double scale;
  late Offset origin;
  late Canvas canvas;
  final fill = Paint()..isAntiAlias = true;
  Offset project(double x, double y, double z) =>
      origin +
      Offset((x * c - y * s) * scale, -((x * s + y * c) * sp + z * cp) * scale);
  void face(List<Offset> points, Color color) {
    final path = Path()..addPolygon(points, true);
    fill.color = color;
    canvas.drawPath(path, fill);
  }

  void box(
    double x,
    double y,
    double z,
    double width,
    double depth,
    double h,
    Color color,
  ) {
    // The near corner follows the depth axis, x*sin(yaw) + y*cos(yaw).
    final dx = s >= 0 ? width / 2 : -width / 2,
        dy = c >= 0 ? depth / 2 : -depth / 2;
    final a = project(x - dx, y - dy, z + h),
        b = project(x + dx, y - dy, z + h),
        d = project(x - dx, y + dy, z + h),
        e = project(x + dx, y + dy, z + h);
    final down = Offset(0, h * cp * scale);
    face([
      a,
      b,
      b + down,
      a + down,
    ], dy > 0 ? color : Color.lerp(color, Colors.black, .16)!);
    face([a, d, d + down, a + down], Color.lerp(color, Colors.black, .31)!);
    face([a, b, e, d], Color.lerp(color, Colors.white, .24)!);
  }

  void badge(Offset pos, String label, bool active) {
    final text = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: "Roboto",
          fontSize: active ? 13 : 10,
          fontWeight: FontWeight.w800,
          color: active ? _ink : _white,
        ),
      ),
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: pos,
        width: text.width + 10,
        height: text.height + 4,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(rect, fill..color = active ? _mint : _ink);
    if (!close && hits.containsKey(label)) {
      hits[label]!.addRRect(rect);
    }
    text.paint(canvas, pos - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    hits.clear();
    if (size.isEmpty) return;
    this.canvas = canvas;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xff406576), _ink],
          radius: .82,
        ).createShader(Offset.zero & size),
    );
    final width = layout.width, depth = layout.depth;
    final projectedWidth = width * c.abs() + depth * s.abs();
    final projectedHeight = (width * s.abs() + depth * c.abs()) * sp + 5.6 * cp;
    scale =
        zoom *
        math.min(
          math.max(1, size.width - 54) / (close ? 6 : projectedWidth),
          math.max(1, size.height - 42) / (close ? 7 : projectedHeight),
        );
    origin = size.center(Offset(-10, scale * (close ? 2.2 : 2.7 * cp))) + pan;
    if (fitRack) {
      // Reserve room for level labels to the left of the front projection.
      scale = math
          .min((size.width - 30) / 5.5, (size.height - 16) / 4.9)
          .clamp(1.0, 48.0);
      origin = size.center(Offset(5, scale * 2.2));
    }
    if (close && rack != null) {
      drawRack(rack!, Offset.zero);
    } else {
      box(0, 0, -.24, width, depth, .24, const Color(0xff273e51));
      final grid = Paint()
        ..color = Colors.white10
        ..strokeWidth = .6;
      for (double x = -width / 2; x < width / 2; x += 2) {
        canvas.drawLine(
          project(x, -depth / 2, 0),
          project(x, depth / 2, 0),
          grid,
        );
      }
      for (double y = -depth / 2; y < depth / 2; y += 2) {
        canvas.drawLine(
          project(-width / 2, y, 0),
          project(width / 2, y, 0),
          grid,
        );
      }
      // Skip offscreen racks while panning a large, zoomed-in plan.
      final bounds = (Offset.zero & size).inflate(8 * scale + 45);
      final visible = _racks.entries
          .where((e) => bounds.contains(project(e.value.dx, e.value.dy, 0)))
          .toList();
      for (final entry in visible) {
        final p = entry.value;
        final shadow = Path()
          ..addPolygon([
            project(p.dx - 2.3, p.dy - .85, .01),
            project(p.dx + 2.3, p.dy - .85, .01),
            project(p.dx + 2.9, p.dy + 1.42, .01),
            project(p.dx - 1.7, p.dy + 1.42, .01),
          ], true);
        canvas.drawPath(
          shadow,
          Paint()
            ..color = Colors.black38
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        box(p.dx, p.dy, 0, 5.05, 2.15, .02, const Color(0xffd3a535));
        box(p.dx, p.dy, .02, 4.9, 2, .02, const Color(0xff172f41));
      }
      if (rack != null) {
        final steps = layout.route(previous, rack!);
        final route = Paint()
          ..color = _mint
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        for (int i = 1; i < steps.length; i++) {
          final a = steps[i - 1], b = steps[i];
          final n = math.max(
            1,
            ((a - b).distance * math.min(scale / 5, 2)).ceil(),
          );
          for (int j = 0; j <= n; j++) {
            final q = Offset.lerp(a, b, j / n)!;
            canvas.drawCircle(project(q.dx, q.dy, .09), 2, route);
          }
        }
      }
      final sorted = visible
        ..sort(
          (a, b) => (s * b.value.dx + c * b.value.dy).compareTo(
            s * a.value.dx + c * a.value.dy,
          ),
        );
      for (final e in sorted) {
        drawRack(e.key, e.value);
      }
      for (final e in sorted.where((e) => e.key != rack)) {
        if (scale * 5 >= 14 + e.key.length * 6) {
          badge(project(e.value.dx, e.value.dy, 4.95), e.key, false);
        }
      }
      if (_racks.containsKey(rack) && previous == null) {
        final door = project(0, layout.entrance, 0);
        canvas.drawCircle(door, 6, Paint()..color = _mint);
        canvas.drawCircle(door, 3, Paint()..color = _ink);
      }
      final p = _racks[rack];
      if (p != null) {
        final end = project(p.dx, p.dy - 2.3, .1);
        canvas.drawCircle(
          end,
          6,
          Paint()
            ..color = _mint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        badge(project(p.dx, p.dy, 5.35), rack!, true);
      }
    }
    canvas.restore();
  }

  void drawRack(String id, Offset center) {
    final x = center.dx, y = center.dy;
    final active = id == rack;
    final steel = active && !close
        ? const Color(0xff00be90)
        : const Color(0xff4e6a84);
    const widths = [1, 2, 3, 4];
    final ordered = s > 0 ? widths.reversed : widths;
    for (int i = 0; i <= 4; i++) {
      final z = i * 1.05 + .12;
      box(x, y, z, 4.6, 1.6, .13, steel);
      if (i == 4) break;
      for (final j in ordered) {
        final px = x + (j - 2.5) * 1.08;
        final highlight =
            active && product?['level'] == i + 1 && product?['bin'] == j;
        if (!highlight &&
            !(layout.occupied[id]?.contains((i + 1, j)) ?? false)) {
          continue;
        }
        box(
          px,
          y,
          z + .14,
          .95,
          1.18,
          .75,
          highlight ? const Color(0xff0ae985) : const Color(0xffb88650),
        );
        if (close && c > 0) {
          box(px, y - .6, z + .25, .3, .02, .18, Colors.white);
          if (scale > 38) {
            for (final d in [-.11, -.075, -.04, .01, .045, .10]) {
              canvas.drawLine(
                project(px + d, y - .62, z + .29),
                project(px + d, y - .62, z + .40),
                Paint()
                  ..color = _ink
                  ..strokeWidth = .8,
              );
            }
          }
          box(px, y - .6, z + .68, .13, .02, .21, const Color(0xfff3cc94));
        }
      }
    }
    for (final u in [-2.23, 2.23]) {
      box(x + u, y + (c > 0 ? -.74 : .74), 0, .13, .13, 4.55, steel);
    }
    final corners = [
      for (final u in [-2.35, 2.35])
        for (final v in [-.85, .85])
          for (final z in [0.0, 4.6]) project(x + u, y + v, z),
    ];
    hits[id] = Path()
      ..addRect(
        Rect.fromLTRB(
          corners.map((p) => p.dx).reduce(math.min),
          corners.map((p) => p.dy).reduce(math.min),
          corners.map((p) => p.dx).reduce(math.max),
          corners.map((p) => p.dy).reduce(math.max),
        ),
      );
    if (close) {
      final level = product?['level'], bin = product?['bin'];
      for (int i = 1; i <= 4; i++) {
        badge(project(-2.62, -.84, i * 1.05 - .32), '$i', i == level);
      }
      if (level is int && bin is int) {
        final pos = project(
          x + (bin - 2.5) * 1.08,
          y + (c > 0 ? -.64 : .64),
          level * 1.05 - .42,
        );
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: pos,
            width: scale * 1.02,
            height: scale * .92,
          ),
          const Radius.circular(5),
        );
        final glow = Paint()
          ..color = _mint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
        canvas.drawRRect(
          rect,
          glow..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawRRect(rect, glow..maskFilter = null);
        badge(pos, '$bin', true);
      }
    }
  }

  @override
  bool shouldRepaint(_Scene old) =>
      old.layout != layout ||
      old.fitRack != fitRack ||
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.zoom != zoom ||
      old.pan != pan ||
      old.close != close ||
      old.product != product ||
      old.rack != rack ||
      old.previous != previous;
}
