import 'dart:typed_data';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _Art('mark')),
  );
}

class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xff102a36),
    child: CustomPaint(
      painter: const _Pattern(),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 112),
                  const SizedBox(height: 14),
                  Text(
                    'Eazyware',
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Pattern extends CustomPainter {
  const _Pattern();
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()
      ..color = const Color(0x5500bb95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    c.save();
    c.translate(s.width / 2, s.height);
    final scale = math.min(s.width / 400, s.height / 700);
    c.scale(scale);
    for (int i = -4; i <= 4; i++) {
      c.save();
      c.translate(i * 88, (i.isEven ? -70 : -116).toDouble());
      c.drawPath(
        Path()
          ..moveTo(-40, 16)
          ..lineTo(0, 0)
          ..lineTo(40, 16)
          ..lineTo(40, 66)
          ..lineTo(0, 82)
          ..lineTo(-40, 66)
          ..close()
          ..moveTo(-40, 16)
          ..lineTo(0, 32)
          ..lineTo(40, 16)
          ..moveTo(0, 32)
          ..lineTo(0, 82)
          ..moveTo(-20, 8)
          ..lineTo(20, 24)
          ..lineTo(20, 36),
        line,
      );
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Pattern oldDelegate) => false;
}

class ProductArt extends StatelessWidget {
  const ProductArt({
    super.key,
    required this.code,
    this.avatar,
    this.size = 56,
  });
  final String code;
  final Object? avatar;
  final double size;
  @override
  Widget build(BuildContext context) {
    final art = avatar;
    if (art is Uint8List) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * .16),
        child: Image.memory(
          art,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ProductArt(code: code, size: size),
        ),
      );
    }
    final sku = art is String ? art : code.toUpperCase();
    if (RegExp(r'^[D-G][0-9]{2}$').hasMatch(sku)) {
      final group = sku.codeUnitAt(0) - 68;
      final position = int.parse(sku.substring(1)) - 41 - group * 12;
      if (position >= 0 && position < 12) {
        const icons = [
          [
            Icons.edit_outlined,
            Icons.menu_book_rounded,
            Icons.content_cut_rounded,
          ],
          [Icons.coffee_outlined, Icons.lightbulb_outline, Icons.home_outlined],
          [
            Icons.local_cafe_outlined,
            Icons.cookie_outlined,
            Icons.rice_bowl_outlined,
          ],
          [Icons.sports_soccer, Icons.fitness_center, Icons.sports_handball],
        ];
        final color = const [
          Color(0xff3767bd),
          Color(0xff007b66),
          Color(0xffbd6b12),
          Color(0xff9259b6),
        ][group];
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .16),
            color: color.withValues(alpha: .13),
          ),
          child: Icon(
            icons[group][position ~/ 4],
            size: size * .58,
            color: Color.lerp(
              color,
              Theme.of(context).colorScheme.onSurface,
              .22,
            ),
          ),
        );
      }
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Art(sku.length > 2 ? sku.substring(0, 2) : sku),
      ),
    );
  }
}

class _Art extends CustomPainter {
  const _Art(this.kind);
  final String kind;
  @override
  bool shouldRepaint(_Art old) => kind != old.kind;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 100);
    Paint fill(int argb) => Paint()..color = Color(argb);
    Paint shade(int a, int b) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(a), Color(b)],
      ).createShader(const Rect.fromLTWH(10, 10, 80, 80));
    void rect(
      double x,
      double y,
      double w,
      double h,
      double radius,
      Paint paint,
    ) => c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      paint,
    );
    void rotate(double angle) {
      c.translate(50, 50);
      c.rotate(angle);
      c.translate(-50, -50);
    }

    final ink = fill(0xff10212e),
        green = fill(0xff00c59b),
        graphite = shade(0xff687787, 0xff151f29),
        silver = shade(0xffffffff, 0xffabbcc8);
    if (kind != 'mark') {
      c.drawOval(
        const Rect.fromLTWH(12, 78, 76, 9),
        fill(0x33163143)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    switch (kind) {
      case 'mark':
        c.drawPath(
          Path()
            ..moveTo(4, 25)
            ..quadraticBezierTo(4, 21, 8, 19)
            ..lineTo(46, 4)
            ..quadraticBezierTo(50, 2, 54, 4)
            ..lineTo(92, 19)
            ..quadraticBezierTo(96, 21, 96, 25)
            ..lineTo(96, 74)
            ..quadraticBezierTo(96, 78, 92, 80)
            ..lineTo(54, 96)
            ..quadraticBezierTo(50, 98, 46, 96)
            ..lineTo(8, 80)
            ..quadraticBezierTo(4, 78, 4, 74)
            ..close(),
          fill(0xff00795f),
        );
        c.drawPath(
          Path()
            ..moveTo(4, 25)
            ..lineTo(50, 42)
            ..lineTo(50, 97)
            ..quadraticBezierTo(48, 97, 46, 96)
            ..lineTo(8, 80)
            ..quadraticBezierTo(4, 78, 4, 74)
            ..close(),
          shade(0xff006651, 0xff009a7a),
        );
        c.drawPath(
          Path()
            ..moveTo(4, 25)
            ..quadraticBezierTo(4, 21, 8, 19)
            ..lineTo(46, 4)
            ..quadraticBezierTo(50, 2, 54, 4)
            ..lineTo(92, 19)
            ..quadraticBezierTo(96, 21, 96, 25)
            ..lineTo(50, 43)
            ..close(),
          shade(0xff00c597, 0xff00a981),
        );
        c.drawPath(
          Path()
            ..moveTo(50, 43)
            ..lineTo(93, 26)
            ..lineTo(93, 37)
            ..lineTo(62, 49)
            ..lineTo(62, 59)
            ..lineTo(87, 49)
            ..lineTo(87, 59)
            ..lineTo(62, 69)
            ..lineTo(62, 80)
            ..lineTo(93, 67)
            ..lineTo(93, 78)
            ..lineTo(50, 96)
            ..close(),
          fill(0xffffffff),
        );
      case 'MS':
        rotate(.57);
        rect(22, 9, 56, 86, 27, ink);
        rect(21, 6, 56, 86, 27, graphite);
        rect(48, 6, 2, 42, 1, ink);
        rect(44, 16, 10, 22, 5, ink);
        rect(46, 18, 6, 17, 3, green);
        c.save();
        c.translate(42, 68);
        c.scale(.14);
        const _Art('mark').paint(c, const Size.square(100));
        c.restore();
      case 'KB':
        rotate(-.2);
        rect(5, 25, 90, 54, 5, ink);
        rect(5, 22, 90, 53, 5, graphite);
        for (int i = 0; i < 10; i++) {
          for (int j = 0; j < 5; j++) {
            if (j == 4 && i > 2 && i < 7) continue;
            final x = 9.0 + i * 8.3, y = 26.0 + j * 9.3;
            rect(
              x,
              y,
              j == 4 && i == 2 ? 40 : 6.8,
              8,
              1.5,
              (i == 0 && j == 0) || (i == 9 && j == 2) ? green : ink,
            );
            rect(x + 2, y + 2, 2, 1, 0, silver);
          }
        }
      case 'HD' || 'HP':
        c.drawPath(
          Path()
            ..moveTo(16, 65)
            ..lineTo(16, 45)
            ..cubicTo(16, -2, 84, -2, 84, 45)
            ..lineTo(84, 65),
          graphite
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10,
        );
        for (final x in [10.0, 68.0]) {
          rect(x, 48, 22, 39, 10, ink);
          rect(x + 3, 51, 16, 33, 8, shade(0xff61798c, 0xff293946));
          rect(x + 6, 61, 10, 3, 1, green);
        }
      case 'CB':
        c.drawPath(
          Path()
            ..moveTo(14, 73)
            ..cubicTo(-12, 0, 83, 0, 83, 41)
            ..cubicTo(83, 84, 26, 92, 26, 46)
            ..cubicTo(26, 5, 90, 19, 84, 72),
          graphite
            ..strokeWidth = 8
            ..style = PaintingStyle.stroke,
        );
        for (final x in [14.0, 84.0]) {
          rect(x - 5, 72, 10, 20, 2, silver);
          rect(x - 8, 62, 16, 19, 3, ink);
          rect(x - 5, 75, 10, 2, 1, green);
        }
      case 'CH':
        rotate(.48);
        for (final x in [37.0, 58.0]) {
          rect(x, 5, 6, 26, 3, graphite);
        }
        rect(19, 23, 62, 63, 12, silver);
        rect(19, 60, 62, 27, 10, fill(0xff97abbe));
        rect(34, 67, 32, 12, 4, ink);
        rect(38, 70, 24, 3, 1, green);
      default:
        final tone = [
          0xffca8955,
          0xff94795e,
          0xff288978,
          0xff597d9a,
        ][kind.codeUnits.fold<int>(0, (n, e) => n + e) % 4];
        c.drawPath(
          Path()
            ..moveTo(10, 30)
            ..lineTo(50, 13)
            ..lineTo(90, 30)
            ..lineTo(90, 74)
            ..lineTo(50, 92)
            ..lineTo(10, 74)
            ..close(),
          fill(tone),
        );
        c.drawPath(
          Path()
            ..moveTo(10, 30)
            ..lineTo(50, 13)
            ..lineTo(90, 30)
            ..lineTo(50, 47)
            ..close(),
          fill(0x55ffffff),
        );
        c.drawPath(
          Path()
            ..moveTo(90, 30)
            ..lineTo(50, 47)
            ..lineTo(50, 92)
            ..lineTo(90, 74)
            ..close(),
          fill(0x44000000),
        );
        c.drawPath(
          Path()
            ..moveTo(25, 23)
            ..lineTo(34, 19)
            ..lineTo(75, 36)
            ..lineTo(75, 50)
            ..lineTo(66, 54)
            ..lineTo(66, 40)
            ..close(),
          fill(0x88fff8d3),
        );
        c.save();
        c.translate(20, 48);
        c.skew(0, .43);
        rect(0, 0, 22, 13, 1, fill(0xffffffff));
        for (int i = 0; i < 6; i++) {
          rect(2 + i * 3.0, 2, i.isEven ? 1 : 2, 9, 0, ink);
        }
        c.restore();
    }
    c.restore();
  }
}
